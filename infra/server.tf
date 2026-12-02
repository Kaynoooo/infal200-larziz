# Étage App de MISSION3.md, rendu élastique par la mission 4 : un groupe Auto Scaling
# lance de 2 à 6 serveurs d'application dans App a et App b, derrière le répartiteur de charge.
# AWS ajoute des serveurs quand le processeur moyen dépasse la cible, et en retire quand il redescend.
# Les serveurs n'ont pas d'IP publique et s'administrent par Session Manager ; tous utilisent la base RDS.

locals {
  # Port de l'application sur chaque serveur, celui que contrôle le répartiteur de charge.
  app_port = 80
  image    = "ghcr.io/kaynoooo/infal200-larziz:latest"
}

# Dernière image Ubuntu 24.04 officielle, publiée par Canonical dans AWS.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Le modèle de serveur : ce que l'Auto Scaling lance à chaque fois qu'il ajoute un serveur.
resource "aws_launch_template" "app" {
  name                   = var.name
  description            = "Serveur d'application Logisud"
  image_id               = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.app.id]
  update_default_version = true

  iam_instance_profile {
    name = var.instance_profile
  }

  # Script de démarrage avec l'adresse et le mot de passe de la base.
  user_data = base64encode(templatefile("${path.module}/app-user-data.sh.tftpl", {
    db_host               = aws_db_instance.main.address
    db_password           = random_password.db.result
    image                 = local.image
    app_port              = local.app_port
    load_endpoint_enabled = var.load_test
  }))

  # IMDSv2 obligatoire.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  # Mesure du processeur chaque minute (au lieu de 5) : l'Auto Scaling réagit plus vite.
  monitoring {
    enabled = true
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name      = var.name
      Project   = "logisud"
      ManagedBy = "opentofu"
    }
  }

  lifecycle {
    # Canonical publie régulièrement une nouvelle image : elle sert aux prochains serveurs,
    # sans créer une nouvelle version du modèle à chaque tofu apply.
    ignore_changes = [image_id]
  }

  # Le script de démarrage télécharge Docker, le dépôt et l'image : la sortie par la NAT doit être prête.
  depends_on = [aws_route_table_association.this, aws_nat_gateway.this]
}

# Le groupe Auto Scaling : il garde entre asg_min et asg_max serveurs, répartis sur App a et App b,
# et les inscrit lui-même dans le groupe cible du répartiteur.
resource "aws_autoscaling_group" "app" {
  name                = var.name
  min_size            = var.asg_min
  max_size            = var.asg_max
  vpc_zone_identifier = [aws_subnet.this["app-a"].id, aws_subnet.this["app-b"].id]
  target_group_arns   = [aws_lb_target_group.app.arn]

  # Un serveur que le répartiteur juge malade est remplacé. Le délai de grâce laisse
  # au nouveau serveur le temps d'installer Docker et de démarrer l'application.
  health_check_type         = "ELB"
  health_check_grace_period = 300
  default_instance_warmup   = 120

  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }

  # Une nouvelle version du modèle (script de démarrage modifié, load_test changé) remplace
  # les serveurs un par un, en gardant au moins la moitié en service.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  # Courbes du nombre de serveurs dans la console (onglet Surveillance du groupe).
  metrics_granularity = "1Minute"
  enabled_metrics = [
    "GroupDesiredCapacity",
    "GroupInServiceInstances",
    "GroupPendingInstances",
    "GroupTerminatingInstances",
  ]

  tag {
    key                 = "Name"
    value               = var.name
    propagate_at_launch = true
  }

  # desired_capacity n'est pas fixé : c'est la règle d'Auto Scaling qui le pilote.
}

# La règle : garder le processeur moyen du groupe autour de cpu_target %.
# Au-dessus, AWS ajoute des serveurs en quelques minutes ; en dessous pendant environ
# 15 minutes, il en retire, jamais sous asg_min.
resource "aws_autoscaling_policy" "cpu" {
  name                   = "${var.name}-cpu-${var.cpu_target}"
  autoscaling_group_name = aws_autoscaling_group.app.name
  policy_type            = "TargetTrackingScaling"

  target_tracking_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ASGAverageCPUUtilization"
    }
    target_value = var.cpu_target
  }
}

# Fait durer tofu apply jusqu'à ce que la plateforme soit utilisable : au moins asg_min serveurs
# « healthy » dans le répartiteur, et l'application qui répond.
resource "terraform_data" "app_ready" {
  count = var.wait_for_app ? 1 : 0

  triggers_replace = [aws_autoscaling_group.app.arn, aws_launch_template.app.latest_version]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      url="http://${aws_lb.app.dns_name}/health/live"
      deadline=$(( $(date +%s) + 1200 ))
      fail() { echo "$1. Journal d'un serveur : sudo tail -50 /var/log/cloud-init-output.log" >&2; exit 1; }

      echo "Attente d'au moins ${var.asg_min} serveurs en bonne santé dans le répartiteur"
      until [ "$(aws elbv2 describe-target-health --region ${var.region} \
          --target-group-arn ${aws_lb_target_group.app.arn} \
          --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" \
          --output text | tr -d '\r')" -ge ${var.asg_min} ]; do
        [ "$(date +%s)" -ge "$deadline" ] && fail "Serveurs pas en bonne santé après 20 minutes"
        sleep 10
      done

      until curl -fs --max-time 5 "$url" >/dev/null; do
        [ "$(date +%s)" -ge "$deadline" ] && fail "Le répartiteur ne répond pas"
        sleep 5
      done
      echo "Application prête : $url"
    EOT
  }

  depends_on = [aws_lb_listener.http, aws_autoscaling_group.app]
}
