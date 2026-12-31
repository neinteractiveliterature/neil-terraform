# Intercode's staging deployment, for rehearsing signup rounds. It shares production's database server, but has its own
# database, login, queues, uploads bucket, Sentry project and cluster.

locals {
  # Set to false between rehearsals to remove all of it, including the staging database
  intercode_staging_enabled = true
  # The load balancer bills by the hour even with nothing behind it. Set to true and apply before scaling staging up.
  intercode_staging_load_balancer_enabled = false

  intercode_staging_domain = "staging.neilhosting.net"
}

# Staging's own cluster, instances and load balancer, built from the same module as
# production's so that scaling behaves the same way without moving production's instances.
module "staging_ecs_cluster" {
  source = "./modules/ecs_cluster"
  count  = local.intercode_staging_enabled ? 1 : 0

  name                 = "neil-staging"
  alarms_sns_topic_arn = module.intercode_staging_deployment[0].alarm_sns_topic_arn
  vpc_id               = module.shared_infrastructure.vpc_id

  load_balancer_enabled = local.intercode_staging_load_balancer_enabled
  # No instances while no tasks are wanted
  min_size = 0

  ingress = local.intercode_staging_load_balancer_enabled ? {
    default = {
      certificate_key  = local.intercode_staging_domain
      target_group_arn = module.intercode_staging_deployment[0].lb_target_group_arn
    }
    certificates = module.intercode_staging_deployment[0].certificate_arns
    rules        = {}
  } : null
}

# Not proxied, since Cloudflare's free certificate doesn't cover a second level of subdomain
resource "cloudflare_dns_record" "staging" {
  for_each = toset(local.intercode_staging_enabled && local.intercode_staging_load_balancer_enabled ? [local.intercode_staging_domain, "*.${local.intercode_staging_domain}"] : [])

  zone_id = module.managed_domains.neilhosting_net.id
  name    = each.value
  type    = "CNAME"
  content = module.staging_ecs_cluster[0].lb_dns_name
  proxied = false
  ttl     = 1
}

module "intercode_staging_deployment" {
  source = "./modules/intercode_deployment"
  count  = local.intercode_staging_enabled ? 1 : 0

  intercode_host             = "www.${local.intercode_staging_domain}"
  intercode_ref              = local.intercode_ref
  neil_modules_ref           = local.neil_modules_ref
  security_headers_policy_id = aws_cloudfront_response_headers_policy.security_headers.id
  cloudwatch_log_group       = "intercode_staging"

  name                     = "intercode_staging"
  iam_name_prefix          = "intercode-staging-ecs"
  ssm_path                 = "/intercode_staging"
  alarm_email_destinations = toset(["natbudin@gmail.com"])
  # Staging holds a copy of real attendee data
  email_simulator_only = true

  uploads = {
    bucket_name        = "neil-intercode-staging-uploads"
    domain_name        = "uploads.staging.neilhosting.net"
    cloudflare_zone_id = module.managed_domains.neilhosting_net.id
  }

  sentry = {
    organization  = sentry_organization.neil.slug
    team          = sentry_team.neil.slug
    project_slug  = "intercode-staging"
    release_token = local.secrets["intercode_sentry_release_token"]
  }

  cluster = {
    id                     = module.staging_ecs_cluster[0].cluster_id
    name                   = module.staging_ecs_cluster[0].cluster_name
    capacity_provider_name = module.staging_ecs_cluster[0].capacity_provider_name
    vpc_id                 = module.shared_infrastructure.vpc_id
    load_balancer = local.intercode_staging_load_balancer_enabled ? {
      arn_suffix = module.staging_ecs_cluster[0].lb_arn_suffix
    } : null
  }

  database = {
    name        = "intercode_staging"
    user        = "intercode_staging"
    endpoint    = module.shared_infrastructure.production_db_endpoint
    resource_id = module.shared_infrastructure.production_db_resource_id
    # So that staging can't use up the server's connections
    connection_limit = 80
    privileges       = ["CONNECT", "CREATE", "TEMPORARY"]
    # Switching staging off removes the database with everything else
    prevent_destroy = false
  }

  assets = {
    bucket_name        = "neil-intercode-staging-assets"
    host               = "assets.staging.neilhosting.net"
    cloudflare_zone_id = module.managed_domains.neilhosting_net.id
  }

  github = {
    repo_name         = github_repository.intercode.name
    repo_full_name    = github_repository.intercode.full_name
    oidc_provider_arn = module.github-oidc.oidc_provider_arn
    set_variables     = false
  }

  service = {
    # Nothing runs until the database has been loaded and scrubbed; then set the counts with "aws ecs update-service"
    web_count    = 0
    worker_count = 0
    autoscaling  = true
    # Keeps staging's queues and scheduled rules apart from production's
    extra_environment = {
      QUEUE_NAME_PREFIX = "intercode_staging"
    }
  }

  certificates = {
    managed = {
      (local.intercode_staging_domain) = {
        zone_id = module.managed_domains.neilhosting_net.id
        names   = ["*.${local.intercode_staging_domain}", local.intercode_staging_domain]
      }
    }
  }
}
