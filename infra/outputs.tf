output "app_url" {
  description = "Adresse de l'application : le nom DNS du répartiteur de charge, qui ne change pas."
  value       = "http://${aws_lb.app.dns_name}"
}

output "app_servers" {
  description = "Serveurs d'application par zone : identifiant et adresse privée (ils n'ont pas d'adresse publique)."
  value       = { for zone, instance in aws_instance.app : zone => "${instance.id} ${instance.private_ip}" }
}

output "shell_commands" {
  description = "Terminal sur chaque serveur par Session Manager (plugin Session Manager requis), sans SSH ni clé."
  value       = { for zone, instance in aws_instance.app : zone => "aws ssm start-session --target ${instance.id}" }
}

output "db_endpoint" {
  description = "Base principale (Data a), joignable seulement depuis les serveurs d'application."
  value       = aws_db_instance.main.address
}

output "db_replica_endpoint" {
  description = "Réplica en lecture (Data b), à promouvoir si la zone a tombe."
  value       = var.db_replica ? aws_db_instance.replica[0].address : null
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
