# Intercode's staging deployment (modules/intercode_staging), for rehearsing signup rounds

locals {
  # Set to false between rehearsals to remove all of it, including the staging database
  intercode_staging_enabled = true
  # The load balancer bills by the hour even with nothing behind it. Set to true and apply before scaling staging up.
  intercode_staging_load_balancer_enabled = false
}

module "intercode_staging" {
  source = "./modules/intercode_staging"
  count  = local.intercode_staging_enabled ? 1 : 0

  load_balancer_enabled = local.intercode_staging_load_balancer_enabled

  intercode_ref            = local.intercode_ref
  alarm_email_destinations = local.intercode_production_alarm_email_destinations
  database_instance = {
    endpoint    = aws_db_instance.neil_production.endpoint
    resource_id = aws_db_instance.neil_production.resource_id
  }
  vpc_id                     = aws_vpc.main.id
  subnet_ids                 = [for subnet in data.aws_subnet.ecs : subnet.id]
  alb_security_group_id      = aws_security_group.alb.id
  instance_security_group_id = aws_security_group.ecs_instance.id
  instance_profile_arn       = aws_iam_instance_profile.ecs_instance.arn
  ami_id                     = aws_launch_template.ecs.image_id
  cloudflare_zone_id         = cloudflare_zone.neilhosting_net.id
  sentry_organization        = sentry_organization.neil.slug
  sentry_team                = sentry_team.neil.slug
  sentry_release_token       = local.secrets["intercode_sentry_release_token"]
}
