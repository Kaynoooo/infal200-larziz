output "instance_id" {
  description = "Identifiant de l'instance EC2."
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "Adresse IPv4 publique (elle change à chaque redémarrage du lab : tofu apply -refresh-only)."
  value       = aws_instance.app.public_ip
}

output "public_dns" {
  description = "Nom DNS public de l'instance."
  value       = aws_instance.app.public_dns
}

output "app_url" {
  description = "Adresse de l'application."
  value       = "http://${aws_instance.app.public_ip}:${local.app_port}"
}

output "ssh_command" {
  description = "Connexion d'administration (clé privée de la paire vockey, droits 400)."
  value       = "ssh -i ~/.ssh/labsuser ec2-user@${aws_instance.app.public_ip}"
}
