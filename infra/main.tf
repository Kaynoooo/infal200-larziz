# Mission 2 : le serveur de scripts/server-up.sh, décrit en OpenTofu.
# Même image, même type, même pare-feu, même script de démarrage (scripts/server-user-data.sh).

locals {
  # Port de l'application sur le serveur : APP_PORT=80 dans le .env écrit par server-user-data.sh.
  app_port = 80
}

# Dernière image Ubuntu 24.04 officielle, publiée par Canonical dans AWS.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Réseau par défaut du compte : on le retrouve dans n'importe quel compte Learner Lab.
data "aws_vpc" "default" {
  default = true
}

# Pare-feu : seul le site web est ouvert. Aucun port d'administration, pas de SSH (22).
resource "aws_security_group" "app" {
  name        = var.name
  description = "Logisud mission 2 - web only, admin through Session Manager"
  vpc_id      = data.aws_vpc.default.id

  tags = {
    Name = var.name
  }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.app.id
  description       = "Site web, acces public"
  ip_protocol       = "tcp"
  from_port         = local.app_port
  to_port           = local.app_port
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.app.id
  description       = "Tout le trafic sortant (paquets, depot, images Docker)"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# Le serveur. Pas de paire de clés : personne ne peut s'y connecter en SSH, même avec une clé.
# L'administration passe par Session Manager, grâce au rôle LabRole du profil d'instance.
resource "aws_instance" "app" {
  ami                         = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type               = var.instance_type
  iam_instance_profile        = var.instance_profile
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = true

  # Le même script de démarrage que server-up.sh ; le modifier recrée le serveur.
  user_data                   = file("${path.module}/../scripts/server-user-data.sh")
  user_data_replace_on_change = true

  # IMDSv2 obligatoire.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  tags = {
    Name = var.name
  }

  lifecycle {
    # Canonical publie régulièrement une nouvelle image : elle sert aux prochains serveurs,
    # sans remplacer celui qui tourne à chaque tofu apply.
    ignore_changes = [ami]
  }
}

# Fait durer tofu apply jusqu'à ce que le serveur soit utilisable, comme les étapes 5 et 6
# de server-up.sh : `time tofu apply` donne alors la durée complète de reconstruction.
resource "terraform_data" "app_ready" {
  count = var.wait_for_app ? 1 : 0

  triggers_replace = [aws_instance.app.id]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      url="http://${aws_instance.app.public_ip}/health/live"
      deadline=$(( $(date +%s) + 900 ))

      echo "Attente de l'application sur $url (installation de Docker et démarrage, quelques minutes)"
      until curl -fs --max-time 5 "$url" >/dev/null; do
        if [ "$(date +%s)" -ge "$deadline" ]; then
          echo "L'application ne répond pas après 15 minutes. Journal : sudo tail -50 /var/log/cloud-init-output.log" >&2
          exit 1
        fi
        sleep 10
      done
      echo "Application prête : $url"

      echo "Attente de l'accès d'administration par Session Manager"
      until [ "$(aws ssm describe-instance-information --region ${var.region} \
          --filters Key=InstanceIds,Values=${aws_instance.app.id} \
          --query 'InstanceInformationList[0].PingStatus' --output text | tr -d '\r')" = "Online" ]; do
        if [ "$(date +%s)" -ge "$deadline" ]; then
          echo "Le serveur ne s'est pas enregistré auprès de Session Manager après 15 minutes." >&2
          exit 1
        fi
        sleep 5
      done
      echo "Session Manager prêt"
    EOT
  }
}
