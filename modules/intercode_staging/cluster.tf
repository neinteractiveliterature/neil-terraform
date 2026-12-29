# Staging's own cluster, instances and load balancer, built from the same module as
# production's so that scaling behaves the same way without moving production's instances.

module "staging_ecs_cluster" {
  source = "../ecs_cluster"

  name                 = "neil-staging"
  alarms_sns_topic_arn = module.deployment.alarm_sns_topic_arn
  vpc_id               = var.vpc_id

  load_balancer_enabled = var.load_balancer_enabled
  # No instances while no tasks are wanted
  min_size = 0

  ingress = var.load_balancer_enabled ? {
    default = {
      certificate_key  = local.domain
      target_group_arn = module.deployment.lb_target_group_arn
    }
    certificates = module.deployment.certificate_arns
    rules        = {}
  } : null
}

# Not proxied, since Cloudflare's free certificate doesn't cover a second level of subdomain
resource "cloudflare_dns_record" "staging" {
  for_each = toset(var.load_balancer_enabled ? [local.domain, "*.${local.domain}"] : [])

  zone_id = var.cloudflare_zone_id
  name    = each.value
  type    = "CNAME"
  content = module.staging_ecs_cluster.lb_dns_name
  proxied = false
  ttl     = 1
}
