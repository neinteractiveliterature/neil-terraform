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

  intercode_ref             = local.intercode_ref
  neil_modules_ref          = local.neil_modules_ref
  assets_cloudflare_zone_id = cloudflare_zone.neilhosting_net.id
  cloudflare_account_id     = cloudflare_account.neil.id
  github_repo_name          = github_repository.intercode.name
  github_repo_full_name     = github_repository.intercode.full_name
  github_oidc_provider_arn  = module.github-oidc.oidc_provider_arn
  alarm_email_destinations = toset([
    "natbudin@gmail.com"
  ])
  database_instance = {
    endpoint    = module.shared_infrastructure.production_db_endpoint
    resource_id = module.shared_infrastructure.production_db_resource_id
  }
  vpc_id                           = module.shared_infrastructure.vpc_id
  cloudflare_zone_id               = cloudflare_zone.neilhosting_net.id
  sentry_organization              = sentry_organization.neil.slug
  sentry_team                      = sentry_team.neil.slug
  sentry_release_token             = local.secrets["intercode_sentry_release_token"]
  ecs_cluster_alarms_sns_topic_arn = module.intercode_production.alarm_sns_topic_arn
  add_security_headers_arn         = aws_lambda_function.addSecurityHeaders.qualified_arn
}
