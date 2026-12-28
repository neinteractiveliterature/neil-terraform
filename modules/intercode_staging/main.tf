# Intercode's staging deployment, for rehearsing signup rounds. It shares production's database server, but has its own
# database, login, queues, uploads bucket, Sentry project and cluster.

locals {
  name = "intercode_staging"
}

# ---------------------------------------------------------------------------
# Database, on production's server
# ---------------------------------------------------------------------------

resource "random_password" "db" {
  length  = 32
  special = false
}

resource "postgresql_role" "staging" {
  name     = local.name
  login    = true
  password = random_password.db.result
  # So that staging can't use up the server's connections
  connection_limit = 80

  # Granted below
  lifecycle {
    ignore_changes = [roles]
  }
}

resource "postgresql_grant_role" "staging_rds_iam" {
  role       = postgresql_role.staging.name
  grant_role = "rds_iam"
}

# Owned by the staging role, so that it can restore into the public schema and run migrations
resource "postgresql_database" "staging" {
  name  = local.name
  owner = postgresql_role.staging.name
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

  depends_on = [postgresql_role.staging]
}

resource "postgresql_grant" "public_revoke" {
  database    = postgresql_database.staging.name
  role        = "public"
  object_type = "database"
  privileges  = []

  depends_on = [postgresql_grant.connect]
}

resource "terraform_data" "database_url" {
  input = "postgres://${postgresql_role.staging.name}@${var.database_instance.endpoint}/${postgresql_database.staging.name}?sslrootcert=rds-global-bundle.pem&aws_rds_iam_auth_token_generator=default"

  depends_on = [postgresql_grant_role.staging_rds_iam]
}

# ---------------------------------------------------------------------------
# Queues, uploads, IAM user and settings. There are deliberately no Twilio, Stripe, Turnstile, email forwarding or SES
# receiving settings.
# ---------------------------------------------------------------------------

module "aws_resources" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${var.intercode_ref}.tar.gz//intercode-${var.intercode_ref}/terraform/modules/intercode_aws_resources"

  name                     = local.name
  s3_bucket_name           = "neil-intercode-staging-uploads"
  alarm_email_destinations = var.alarm_email_destinations
  database_url             = terraform_data.database_url.output
  default_currency         = "USD"
  assets_host              = "assets.neilhosting.net"
  # The app needs one to link to uploads. Staging has no CDN for them, so it serves them itself.
  uploads_host             = "https://www.staging.neilhosting.net"
  cloudwatch_log_group     = local.name
  intercode_host           = "www.staging.neilhosting.net"

  autoscale = {
    min_instances = 2
    max_instances = 10
  }
}

# New buckets refuse ACLs, and the module sets one
resource "aws_s3_bucket_ownership_controls" "uploads" {
  bucket = module.aws_resources.s3_bucket_name

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_iam_group_policy" "rds_iam_auth" {
  name  = "rds-iam-auth"
  group = module.aws_resources.iam_group_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "RdsIamAuthConnect"
      Effect   = "Allow"
      Action   = "rds-db:connect"
      Resource = "arn:aws:rds-db:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:dbuser:${var.database_instance.resource_id}/${postgresql_role.staging.name}"
    }]
  })
}

# Staging holds a copy of real attendee data, so it may only email Amazon's simulator, and may not touch production's
# scheduled rules (which the module's policy would otherwise allow)
resource "aws_iam_group_policy" "guardrails" {
  name  = "staging-guardrails"
  group = module.aws_resources.iam_group_name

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

  ssm_name             = local.name
  organization         = var.sentry_organization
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

  depends_on = [module.aws_resources, module.sentry]
}

locals {
  # Read through the listener when there is one, so that the web service is only created once the target group has a load
  # balancer
  web_target_group_arn = var.load_balancer_enabled ? aws_lb_listener.https[0].default_action[0].target_group_arn : aws_lb_target_group.staging.arn
}

module "ecs" {
  source = "../intercode_ecs"

  name                   = local.name
  iam_name_prefix        = "intercode-staging-ecs"
  cluster_id             = aws_ecs_cluster.staging.id
  cluster_name           = aws_ecs_cluster_capacity_providers.staging.cluster_name
  capacity_provider_name = aws_ecs_capacity_provider.staging.name
  target_group_arn       = local.web_target_group_arn
  alarm_sns_topic_arn    = module.aws_resources.alarm_sns_topic_arn
  ssm_path               = terraform_data.ssm_path.output
  autoscaling            = true

  # Nothing runs until the database has been loaded and scrubbed; then set the counts with "aws ecs update-service"
  web_count    = 0
  worker_count = 0

  # Keeps staging's queues and scheduled rules apart from production's
  extra_environment = {
    QUEUE_NAME_PREFIX = local.name
  }

  triggers = {
    aws_resources_version = module.aws_resources.ssm_parameters_version
    sentry_version        = module.sentry.ssm_parameters_version
  }
}

output "alb_dns_name" {
  value = one(aws_lb.staging[*].dns_name)
}
