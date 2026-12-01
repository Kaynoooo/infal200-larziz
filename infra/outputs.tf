output "instance_id" {
  description = "Identifiant de l'instance EC2."
  value       = aws_instance.app.id
}

output "public_ip" {
  description = "Adresse IPv4 publique (elle change à chaque redémarrage du lab : tofu apply -refresh-only)."
  value       = aws_instance.app.public_ip
}

output "app_url" {
  description = "Adresse de l'application."
  value       = "http://${aws_instance.app.public_ip}"
}

output "shell_command" {
  description = "Terminal sur le serveur par Session Manager (plugin Session Manager requis), sans SSH ni clé."
  value       = "aws ssm start-session --target ${aws_instance.app.id}"
}
