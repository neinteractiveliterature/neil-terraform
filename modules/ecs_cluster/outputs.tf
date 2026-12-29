
output "cluster_id" {
  value = aws_ecs_cluster.this.id
}

output "cluster_arn" {
  value = aws_ecs_cluster.this.arn
}

output "cluster_name" {
  # Read from the association, so that the services are created after it
  value = aws_ecs_cluster_capacity_providers.this.cluster_name
}

output "capacity_provider_name" {
  # Force this to depend on the capacity provider having been associated before we'll provide its name
  value = one([
    for p in aws_ecs_cluster_capacity_providers.this.capacity_providers :
    p if p == aws_ecs_capacity_provider.ec2.name
  ])
}

output "autoscaling_group_name" {
  value = aws_autoscaling_group.ecs.name
}

output "lb_arn" {
  value = one(aws_lb.this[*].arn)
}

output "lb_arn_suffix" {
  value = one(aws_lb.this[*].arn_suffix)
}

output "lb_dns_name" {
  value = one(aws_lb.this[*].dns_name)
}

output "https_listener_arn" {
  value = one(aws_lb_listener.https[*].arn)
}
