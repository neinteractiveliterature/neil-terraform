# Intercode's staging deployment, for rehearsing signup rounds. It shares production's database server, but has its own
# database, login, queues, uploads bucket, Sentry project and cluster.

locals {
  name   = "intercode_staging"
  domain = "staging.neilhosting.net"
}

# ---------------------------------------------------------------------------
# Database, on production's server
# ---------------------------------------------------------------------------

# Owned by the staging role, so that it can restore into the public schema and run migrations
resource "postgresql_database" "staging" {
  name  = local.name
  owner = module.deployment.db_user_name
}

resource "postgresql_grant" "connect" {
  for_each = {
    (local.name) = ["CONNECT", "CREATE", "TEMPORARY"]
    neiladmin    = ["CONNECT"]
  }

  database    = postgresql_database.staging.name
  role        = each.key
  object_type = "database"
  privileges  = each.value
}

resource "postgresql_grant" "public_revoke" {
  database    = postgresql_database.staging.name
  role        = "public"
  object_type = "database"
  privileges  = []

  depends_on = [postgresql_grant.connect]
}

# New buckets refuse ACLs, and the module sets one
resource "aws_s3_bucket_ownership_controls" "uploads" {
  bucket = module.deployment.uploads_bucket_name

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# Staging holds a copy of real attendee data, so it may only email Amazon's simulator, and may not touch production's
# scheduled rules (which the module's policy would otherwise allow)
resource "aws_iam_group_policy" "guardrails" {
  name  = "staging-guardrails"
  group = module.deployment.iam_group_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "OnlyEmailTheSimulator"
        Effect    = "Deny"
        Action    = ["ses:SendEmail", "ses:SendRawEmail"]
        Resource  = "*"
        Condition = { "ForAnyValue:StringNotLike" = { "ses:Recipients" = "*@simulator.amazonses.com" } }
      },
      {
        Sid      = "NoBounces"
        Effect   = "Deny"
        Action   = "ses:SendBounce"
        Resource = "*"
      },
      {
        Sid      = "LeaveProductionRulesAlone"
        Effect   = "Deny"
        Action   = ["events:PutRule", "events:PutTargets"]
        Resource = "arn:aws:events:*:${data.aws_caller_identity.current.account_id}:rule/*intercode_production*"
      },
    ]
  })
}

resource "sentry_project" "staging" {
  organization = var.sentry_organization

  teams    = [var.sentry_team]
  name     = "intercode-staging"
  slug     = "intercode-staging"
  platform = "ruby-rails"
}

module "sentry" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${var.intercode_ref}.tar.gz//intercode-${var.intercode_ref}/terraform/modules/sentry"

  ssm_name     = local.name
  organization = var.sentry_organization
  # The id is the slug, but unknown until the project exists, which puts off reading its keys until then
  project              = sentry_project.staging.id
  release_token        = var.sentry_release_token
  traces_sample_rate   = "1.0"
  profiles_sample_rate = "1.0"
}

# ---------------------------------------------------------------------------
# Services
# ---------------------------------------------------------------------------

# Holds back reading the parameters until they exist, the first time
resource "terraform_data" "ssm_path" {
  input = "/${local.name}"

  depends_on = [module.sentry]
}

module "deployment" {
  source = "../intercode_deployment"

  intercode_host            = "www.staging.neilhosting.net"
  intercode_ref             = var.intercode_ref
  neil_modules_ref          = var.neil_modules_ref
  github_repo_name          = var.github_repo_name
  github_repo_full_name     = var.github_repo_full_name
  github_variables_enabled  = false
  github_oidc_provider_arn  = var.github_oidc_provider_arn
  assets_host               = "assets.staging.neilhosting.net"
  assets_bucket_name        = "neil-intercode-staging-assets"
  assets_cloudflare_zone_id = var.assets_cloudflare_zone_id
  add_security_headers_arn  = var.add_security_headers_arn

  db_name = "intercode_staging"
  db_user = "intercode_staging"
  # So that staging can't use up the server's connections
  db_connection_limit   = 80
  cloudwatch_log_group  = local.name
  db_resource_id        = var.database_instance.resource_id
  db_endpoint           = var.database_instance.endpoint
  cloudflare_account_id = var.cloudflare_account_id
  turnstile_domains     = ["www.staging.neilhosting.net"]

  name                     = local.name
  iam_name_prefix          = "intercode-staging-ecs"
  vpc_id                   = var.vpc_id
  cluster_id               = module.staging_ecs_cluster.cluster_id
  cluster_name             = module.staging_ecs_cluster.cluster_name
  capacity_provider_name   = module.staging_ecs_cluster.capacity_provider_name
  ssm_path                 = terraform_data.ssm_path.output
  autoscaling              = true
  alarm_email_destinations = var.alarm_email_destinations

  # Nothing runs until the database has been loaded and scrubbed; then set the counts with "aws ecs update-service"
  web_count    = 0
  worker_count = 0

  # Keeps staging's queues and scheduled rules apart from production's
  extra_environment = {
    QUEUE_NAME_PREFIX = local.name
  }

  triggers = {
    sentry_version = module.sentry.ssm_parameters_version
  }

  uploads = {
    bucket_name        = "neil-intercode-staging-uploads"
    domain_name        = "uploads.staging.neilhosting.net"
    cloudflare_zone_id = var.cloudflare_zone_id
  }

  ecs = {
    cluster_arn  = module.staging_ecs_cluster.cluster_arn
    cluster_name = module.staging_ecs_cluster.cluster_name
  }

  ingress = {
    load_balancer = var.load_balancer_enabled ? {
      arn        = module.staging_ecs_cluster.lb_arn
      arn_suffix = module.staging_ecs_cluster.lb_arn_suffix
    } : null
    managed_certificates = {
      (local.domain) = {
        zone_id = var.cloudflare_zone_id
        names   = ["*.${local.domain}", local.domain]
      }
    }
    external_certificates                  = []
    external_certificates_issued           = []
    validation_records_published_elsewhere = []
  }
}
