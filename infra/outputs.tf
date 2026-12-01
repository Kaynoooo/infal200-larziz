output "app_url" {
  description = "Adresse de l'application : le nom DNS du répartiteur de charge, qui ne change pas."
  value       = "http://${aws_lb.app.dns_name}"
}

output "instance_id" {
  description = "Identifiant du serveur de l'application."
  value       = aws_instance.app.id
}

output "instance_private_ip" {
  description = "Adresse privée du serveur, dans l'étage App (il n'a pas d'adresse publique)."
  value       = aws_instance.app.private_ip
}

output "shell_command" {
  description = "Terminal sur le serveur par Session Manager (plugin Session Manager requis), sans SSH ni clé."
  value       = "aws ssm start-session --target ${aws_instance.app.id}"
}

output "vpc_id" {
  description = "Identifiant du VPC logisud (10.20.0.0/22)."
  value       = aws_vpc.main.id
}

output "subnets" {
  description = "Sous-réseaux par étage et par zone, avec leur plage."
  value       = { for key, subnet in aws_subnet.this : key => "${subnet.id} ${subnet.cidr_block}" }
}

output "nat_public_ips" {
  description = "Adresses publiques des NAT : celles que voit internet quand un serveur de l'étage App sort."
  value       = [for eip in aws_eip.nat : eip.public_ip]
}
