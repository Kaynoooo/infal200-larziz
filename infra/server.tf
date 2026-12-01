# Étage App de MISSION3.md : un serveur d'application dans App a et un dans App b,
# derrière le répartiteur de charge. Sans IP publique, administrés par Session Manager.
# Les deux utilisent la même base RDS (database.tf).

locals {
  # Port de l'application sur chaque serveur, celui que contrôle le répartiteur de charge.
  app_port = 80
  image    = "ghcr.io/kaynoooo/infal200-larziz:latest"
}

# Dernière image Ubuntu 24.04 officielle, publiée par Canonical dans AWS.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Pas de paire de clés et pas d'IP publique : personne ne peut s'y connecter en SSH.
resource "aws_instance" "app" {
  for_each = local.zones

  ami                         = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type               = var.instance_type
  iam_instance_profile        = var.instance_profile
  subnet_id                   = aws_subnet.this["app-${each.key}"].id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = false

  # Script de démarrage avec l'adresse et le mot de passe de la base ; le modifier recrée les serveurs.
  user_data = templatefile("${path.module}/app-user-data.sh.tftpl", {
    db_host     = aws_db_instance.main.address
    db_password = random_password.db.result
    image       = local.image
    app_port    = local.app_port
  })
  user_data_replace_on_change = true

  # IMDSv2 obligatoire.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name = "${var.name}-${each.key}"
  }

  lifecycle {
    # Canonical publie régulièrement une nouvelle image : elle sert aux prochains serveurs,
    # sans remplacer ceux qui tournent à chaque tofu apply.
    ignore_changes = [ami]
  }

  # Le script de démarrage télécharge Docker, le dépôt et l'image : la sortie par la NAT doit être prête.
  depends_on = [aws_route_table_association.this, aws_nat_gateway.this]
}

# Fait durer tofu apply jusqu'à ce que la plateforme soit utilisable : les deux serveurs sont
# « healthy » dans le répartiteur, l'application répond, et Session Manager voit les deux serveurs.
# `time tofu apply` donne alors la durée complète de reconstruction.
resource "terraform_data" "app_ready" {
  count = var.wait_for_app ? 1 : 0

  triggers_replace = [for instance in aws_instance.app : instance.id]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      url="http://${aws_lb.app.dns_name}/health/live"
      deadline=$(( $(date +%s) + 1200 ))
      fail() { echo "$1. Journal d'un serveur : sudo tail -50 /var/log/cloud-init-output.log" >&2; exit 1; }

      echo "Attente des ${length(aws_instance.app)} serveurs en bonne santé dans le répartiteur"
      until [ "$(aws elbv2 describe-target-health --region ${var.region} \
          --target-group-arn ${aws_lb_target_group.app.arn} \
          --query "length(TargetHealthDescriptions[?TargetHealth.State=='healthy'])" \
          --output text | tr -d '\r')" = "${length(aws_instance.app)}" ]; do
        [ "$(date +%s)" -ge "$deadline" ] && fail "Serveurs pas en bonne santé après 20 minutes"
        sleep 10
      done

      until curl -fs --max-time 5 "$url" >/dev/null; do
        [ "$(date +%s)" -ge "$deadline" ] && fail "Le répartiteur ne répond pas"
        sleep 5
      done
      echo "Application prête : $url"

      for id in ${join(" ", [for instance in aws_instance.app : instance.id])}; do
        until [ "$(aws ssm describe-instance-information --region ${var.region} \
            --filters Key=InstanceIds,Values=$id \
            --query 'InstanceInformationList[0].PingStatus' --output text | tr -d '\r')" = "Online" ]; do
          [ "$(date +%s)" -ge "$deadline" ] && fail "$id absent de Session Manager"
          sleep 5
        done
        echo "Session Manager prêt pour $id"
      done
    EOT
  }

  depends_on = [aws_lb_listener.http, aws_lb_target_group_attachment.app]
}
