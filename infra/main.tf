locals {
  # Port publié par le conteneur app dans mission2/user-data.sh : les deux doivent rester égaux.
  app_port = 8000
}

# Réseau par défaut du compte : rien à créer, on le retrouve dans n'importe quel compte Learner Lab.
data "aws_vpc" "default" {
  default = true
}

data "aws_subnet" "app" {
  vpc_id            = data.aws_vpc.default.id
  availability_zone = var.availability_zone
  default_for_az    = true
}

# Pare-feu : l'application est publique, l'administration (SSH) est réservée à l'équipe.
resource "aws_security_group" "app" {
  name        = var.name
  description = "Logisud M2 - app publique sur 8000, SSH reserve a l equipe"
  vpc_id      = data.aws_vpc.default.id

  tags = {
    Name = var.name
  }
}

resource "aws_vpc_security_group_ingress_rule" "app" {
  security_group_id = aws_security_group.app.id
  description       = "Acces public a l application"
  ip_protocol       = "tcp"
  from_port         = local.app_port
  to_port           = local.app_port
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = toset(var.admin_cidrs)

  security_group_id = aws_security_group.app.id
  description       = "Administration SSH, equipe uniquement"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = each.value
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.app.id
  description       = "Tout le trafic sortant (paquets, images Docker)"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# Le serveur : Amazon Linux 2023, Docker, l'appli et PostgreSQL dans deux conteneurs.
resource "aws_instance" "app" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  key_name                    = var.key_name
  iam_instance_profile        = var.instance_profile
  subnet_id                   = data.aws_subnet.app.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = true

  # Script de démarrage versionné ; le modifier recrée le serveur.
  user_data                   = file("${path.module}/mission2/user-data.sh")
  user_data_replace_on_change = true

  # IMDSv2 obligatoire.
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size = 8
    volume_type = "gp3"
  }

  tags = {
    Name = var.name
  }
}

# Fait durer tofu apply jusqu'à ce que l'application réponde :
# `time tofu apply` donne alors la durée complète de reconstruction.
resource "terraform_data" "app_ready" {
  count = var.wait_for_app ? 1 : 0

  triggers_replace = [aws_instance.app.id]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      url="http://${aws_instance.app.public_ip}:${local.app_port}/health/live"
      echo "Attente de l'application sur $url (installation de Docker, quelques minutes)"
      for i in $(seq 1 90); do
        if curl -fs --max-time 5 "$url" >/dev/null; then
          echo "Application prête : $url"
          exit 0
        fi
        sleep 10
      done
      echo "Pas de réponse après 15 min. Sur le serveur : sudo tail -50 /var/log/cloud-init-output.log" >&2
      exit 1
    EOT
  }
}
