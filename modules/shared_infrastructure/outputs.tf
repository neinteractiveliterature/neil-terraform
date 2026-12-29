output "production_lb_dns_name" {
  value = module.production_ecs_cluster.lb_dns_name
}

output "production_lb_arn" {
  value = module.production_ecs_cluster.lb_arn
}

output "production_lb_arn_suffix" {
  value = module.production_ecs_cluster.lb_arn_suffix
}

output "production_ecs_cluster_id" {
  value = module.production_ecs_cluster.cluster_id
}

output "production_ecs_cluster_arn" {
  value = module.production_ecs_cluster.cluster_arn
}

output "production_ecs_cluster_name" {
  value = module.production_ecs_cluster.cluster_name
}

output "production_ecs_https_listener_arn" {
  value = module.production_ecs_cluster.https_listener_arn
}

output "ecs_capacity_provider_name" {
  value = module.production_ecs_cluster.capacity_provider_name
}

output "ecs_autoscaling_group_name" {
  value = module.production_ecs_cluster.autoscaling_group_name
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "production_db_endpoint" {
  value = aws_db_instance.neil_production.endpoint
}

output "production_db_resource_id" {
  value = aws_db_instance.neil_production.resource_id
}

output "production_db_address" {
  value = aws_db_instance.neil_production.address
}

output "production_db_port" {
  value = aws_db_instance.neil_production.port
}

output "safety_phone_number" {
  value = twilio_phone_number.safety.phone_number
}

output "neil_010_phone_number" {
  value = twilio_phone_number.neil_010.phone_number
}
