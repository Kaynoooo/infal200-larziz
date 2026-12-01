# Le serveur de la mission 2 (scripts/server-up.sh), placé dans l'étage App du réseau de la mission 3 :
# sans IP publique, joignable seulement par le répartiteur de charge, administré par Session Manager.
# La base tourne encore dans un conteneur sur ce serveur ; elle passera dans l'étage Data en mission 6.

locals {
  # Port de l'application sur le serveur : APP_PORT=80 dans le .env écrit par server-user-data.sh.
  app_port = 80
}

# Dernière image Ubuntu 24.04 officielle, publiée par Canonical dans AWS.
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

# Pas de paire de clés et pas d'IP publique : personne ne peut s'y connecter en SSH.
resource "aws_instance" "app" {
  ami                         = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type               = var.instance_type
  iam_instance_profile        = var.instance_profile
  subnet_id                   = aws_subnet.this["app-${var.server_zone}"].id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = false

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

  # Le script de démarrage télécharge Docker et le dépôt : la sortie par la NAT doit être prête.
  depends_on = [aws_route_table_association.this, aws_nat_gateway.this]
}

# Fait durer tofu apply jusqu'à ce que la plateforme soit utilisable : l'application répond
# à travers le répartiteur de charge, puis le serveur est « Online » dans Session Manager.
# `time tofu apply` donne alors la durée complète de reconstruction.
resource "terraform_data" "app_ready" {
  count = var.wait_for_app ? 1 : 0

  triggers_replace = [aws_instance.app.id]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = <<-EOT
      url="http://${aws_lb.app.dns_name}/health/live"
      deadline=$(( $(date +%s) + 900 ))

      echo "Attente de l'application sur $url (installation de Docker, puis contrôles du répartiteur)"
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

  depends_on = [aws_lb_listener.http, aws_lb_target_group_attachment.app]
}
