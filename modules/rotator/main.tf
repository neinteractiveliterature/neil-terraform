terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    cloudflare = {
      source = "cloudflare/cloudflare"
    }
    github = {
      source = "integrations/github"
    }
    sentry = {
      source = "jianyuan/sentry"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  # Production keeps the app's plain name, and every other stage adds its own
  app_name = var.stage == "production" ? "rotator" : "rotator-${var.stage}"
}

module "rotator_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = local.app_name
  resource_name_pattern = "rotator-${var.stage}-*"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = var.github.name
    full_name = var.github.full_name
  }
  oidc_provider_arn         = var.github.oidc_provider_arn
  writable_cloudflare_zones = var.writable_cloudflare_zones
  # Rotator sends through the SES API with its functions' roles
  create_smtp_user = false

  set_github_secrets = var.github.set_secrets
}

resource "sentry_project" "rotator" {
  organization = var.sentry.organization

  teams = [var.sentry.team]
  name  = var.sentry.project_name
  slug  = var.sentry.project_slug

  platform = "javascript-react-router"
}

resource "github_actions_secret" "rotator_sentry_org" {
  count = var.github.set_secrets ? 1 : 0

  repository  = var.github.name
  secret_name = "SENTRY_ORG"
  value       = var.sentry.organization
}

resource "github_actions_secret" "rotator_sentry_project" {
  count = var.github.set_secrets ? 1 : 0

  repository  = var.github.name
  secret_name = "SENTRY_PROJECT"
  value       = sentry_project.rotator.slug
}

resource "github_actions_secret" "rotator_sentry_auth_token" {
  count = var.github.set_secrets ? 1 : 0

  repository  = var.github.name
  secret_name = "SENTRY_AUTH_TOKEN"
  value       = var.sentry.release_token
}

# The sst_github_deployment module's policy has no SQS, SNS, CloudWatch or IAM role actions, and its Lambda statement
# can't create the event source mapping that connects the Jobs queue to its consumer. This fills the gap for this app
# only. Everything SST creates is named "rotator-<stage>-*", except SNS topics, which the AWS provider names
# "<logical name>-<hash>" without the app prefix (hence "JobsAlerts-*").
resource "aws_iam_role_policy" "rotator_deploy_sst_resources" {
  name = "sst-resources"
  role = reverse(split("/", module.rotator_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # The secrets sst.config.ts reads at deploy time. They're encrypted with SSM's own key, which needs no KMS grant.
        Sid      = "ReadApplicationSecrets"
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = "arn:aws:ssm:us-east-1:${data.aws_caller_identity.current.account_id}:parameter/rotator/${var.stage}/*"
      },
      {
        Sid    = "ManageJobsQueues"
        Effect = "Allow"
        Action = [
          "sqs:CreateQueue",
          "sqs:DeleteQueue",
          "sqs:GetQueueAttributes",
          "sqs:GetQueueUrl",
          "sqs:SetQueueAttributes",
          "sqs:ListQueueTags",
          "sqs:TagQueue",
          "sqs:UntagQueue",
        ]
        Resource = "arn:aws:sqs:us-east-1:${data.aws_caller_identity.current.account_id}:rotator-${var.stage}-*"
      },
      {
        Sid    = "ManageJobsAlertsTopic"
        Effect = "Allow"
        Action = [
          "sns:CreateTopic",
          "sns:DeleteTopic",
          "sns:GetTopicAttributes",
          "sns:SetTopicAttributes",
          "sns:ListTagsForResource",
          "sns:TagResource",
          "sns:UntagResource",
          "sns:Subscribe",
          "sns:ListSubscriptionsByTopic",
        ]
        Resource = "arn:aws:sns:us-east-1:${data.aws_caller_identity.current.account_id}:JobsAlerts-*"
      },
      {
        # SNS doesn't support resource-level permissions for these
        Sid    = "ManageJobsAlertsSubscriptions"
        Effect = "Allow"
        Action = [
          "sns:GetSubscriptionAttributes",
          "sns:SetSubscriptionAttributes",
          "sns:Unsubscribe",
        ]
        Resource = "*"
      },
      {
        Sid    = "ManageJobsAlarms"
        Effect = "Allow"
        Action = [
          "cloudwatch:PutMetricAlarm",
          "cloudwatch:DeleteAlarms",
          "cloudwatch:ListTagsForResource",
          "cloudwatch:TagResource",
          "cloudwatch:UntagResource",
        ]
        Resource = "arn:aws:cloudwatch:us-east-1:${data.aws_caller_identity.current.account_id}:alarm:rotator-${var.stage}-*"
      },
      {
        # DescribeAlarms doesn't support resource-level permissions
        Sid      = "ReadAlarms"
        Effect   = "Allow"
        Action   = "cloudwatch:DescribeAlarms"
        Resource = "*"
      },
      {
        # Event source mapping ARNs are UUIDs, so they can't be scoped by name. Creating and changing one is limited to
        # this app's functions instead.
        Sid    = "ManageJobsEventSourceMappings"
        Effect = "Allow"
        Action = [
          "lambda:CreateEventSourceMapping",
          "lambda:UpdateEventSourceMapping",
        ]
        Resource = "*"
        Condition = {
          ArnLike = {
            "lambda:FunctionArn" = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:rotator-${var.stage}-*"
          }
        }
      },
      {
        # Tagging a mapping on creation is authorized against the mapping itself, not the function
        Sid    = "TagEventSourceMappings"
        Effect = "Allow"
        Action = [
          "lambda:TagResource",
          "lambda:UntagResource",
          "lambda:ListTags",
        ]
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:event-source-mapping:*"
      },
      {
        Sid    = "ReadAndDeleteEventSourceMappings"
        Effect = "Allow"
        Action = [
          "lambda:GetEventSourceMapping",
          "lambda:DeleteEventSourceMapping",
          "lambda:ListEventSourceMappings",
        ]
        Resource = "*"
      },
      {
        Sid    = "ManageApplicationRoles"
        Effect = "Allow"
        Action = [
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:GetRole",
          "iam:UpdateAssumeRolePolicy",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:PutRolePolicy",
          "iam:GetRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfilesForRole",
          "iam:PassRole",
        ]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/rotator-${var.stage}-*"
      },
      {
        # SST attaches only the basic Lambda logging policy to its function roles
        Sid      = "AttachLambdaLoggingPolicy"
        Effect   = "Allow"
        Action   = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/rotator-${var.stage}-*"
        Condition = {
          ArnEquals = {
            "iam:PolicyARN" = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
          }
        }
      },
      {
        Sid    = "ManageApplicationLogGroups"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:DeleteLogGroup",
          "logs:PutRetentionPolicy",
          "logs:TagResource",
          "logs:UntagResource",
          "logs:ListTagsForResource",
          "logs:ListTagsLogGroup",
        ]
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/rotator-${var.stage}-*"
      },
      {
        # The provider reads a log group by listing them, which is only authorized against this resource
        Sid      = "FindLogGroups"
        Effect   = "Allow"
        Action   = "logs:DescribeLogGroups"
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group::log-stream:"
      },
      {
        # The schedules that run sweeps, such as the daily clean-up of work claims
        Sid    = "ManageSweepSchedules"
        Effect = "Allow"
        Action = [
          "scheduler:CreateSchedule",
          "scheduler:GetSchedule",
          "scheduler:UpdateSchedule",
          "scheduler:DeleteSchedule",
        ]
        Resource = "arn:aws:scheduler:us-east-1:${data.aws_caller_identity.current.account_id}:schedule/default/rotator-${var.stage}-*"
      },
      {
        Sid    = "ManageApplicationFunctions"
        Effect = "Allow"
        Action = [
          "lambda:DeleteFunction",
          "lambda:PutFunctionConcurrency",
          "lambda:DeleteFunctionConcurrency",
          "lambda:RemovePermission",
          "lambda:GetPolicy",
          "lambda:CreateFunctionUrlConfig",
          "lambda:GetFunctionUrlConfig",
          "lambda:UpdateFunctionUrlConfig",
          "lambda:DeleteFunctionUrlConfig",
          "lambda:UntagResource",
          "lambda:ListTags",
        ]
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:rotator-${var.stage}-*"
      },
    ]
  })
}

# BETTER_AUTH_SECRET, which signs session cookies. To rotate, put a new number in front of
# secret_versions (say [2, 1]), apply, and deploy Rotator. The old secret is accepted for 7 more days, long enough for
# every session cookie signed with it to have been re-signed or to have expired.
module "rotator_better_auth_secret" {
  source = "../versioned_secret"

  secret_versions = [1]
}

resource "aws_ssm_parameter" "rotator_better_auth_secret" {
  name = "/rotator/${var.stage}/BETTER_AUTH_SECRET"
  type = "SecureString"
  # The current secret, then each older one with when it expires, which the app enforces
  value = jsonencode({
    current  = module.rotator_better_auth_secret.current
    previous = [for old in module.rotator_better_auth_secret.previous : { secret = old.secret, expiresAt = old.expires_at }]
  })
}

resource "aws_ssm_parameter" "rotator_secret" {
  for_each = var.secrets

  name  = "/rotator/${var.stage}/${each.key}"
  type  = "SecureString"
  value = each.value
}

data "sentry_key" "rotator" {
  organization = var.sentry.organization
  project      = sentry_project.rotator.slug
  first        = true
}

resource "aws_ssm_parameter" "rotator_sentry_dsn" {
  name  = "/rotator/${var.stage}/SENTRY_DSN"
  type  = "SecureString"
  value = data.sentry_key.rotator.dsn["public"]
}

# To rotate the password Rotator connects with, follow docs/rotating-database-passwords.md.
module "rotator_database" {
  source = "../postgres_database"

  name            = var.database.name
  prevent_destroy = var.database.prevent_destroy
  # CREATE is for the drizzle migrator, which runs CREATE SCHEMA IF NOT EXISTS "drizzle" on every deploy
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

resource "aws_ssm_parameter" "rotator_database_url" {
  name  = "/rotator/${var.stage}/DATABASE_URL"
  type  = "SecureString"
  value = "postgres://${module.rotator_database.role_name}:${module.rotator_database.password}@${var.database.endpoint}/${module.rotator_database.name}?sslrootcert=rds-global-bundle.pem"
}
