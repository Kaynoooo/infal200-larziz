output "app_url" {
  description = "Adresse de l'application : le nom DNS du répartiteur de charge, qui ne change pas."
  value       = "http://${aws_lb.app.dns_name}"
}

output "asg_name" {
  description = "Nom du groupe Auto Scaling des serveurs d'application."
  value       = aws_autoscaling_group.app.name
}

output "target_group_arn" {
  description = "Groupe cible du répartiteur, où le groupe Auto Scaling inscrit ses serveurs."
  value       = aws_lb_target_group.app.arn
}

output "list_servers_command" {
  description = "Liste les serveurs du groupe : identifiant, zone, état. Terminal sur l'un d'eux : aws ssm start-session --target <id>."
  value       = "aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names ${aws_autoscaling_group.app.name} --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output table"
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
