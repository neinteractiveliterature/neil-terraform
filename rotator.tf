resource "github_repository" "rotator" {
  name                   = "rotator"
  has_issues             = true
  has_projects           = true
  has_wiki               = false
  allow_auto_merge       = true
  delete_branch_on_merge = true
}

resource "github_repository_vulnerability_alerts" "rotator" {
  repository = github_repository.rotator.name
}

module "rotator_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${local.neil_modules_ref}"

  app_name              = "rotator"
  cloudflare_account_id = cloudflare_account.neil.id
  github_repository = {
    name      = github_repository.rotator.name
    full_name = github_repository.rotator.full_name
  }
  oidc_provider_arn         = module.github-oidc.oidc_provider_arn
  writable_cloudflare_zones = [module.managed_domains.interactiveliterature_org.id]
  # Rotator sends through the SES API with its functions' roles
  create_smtp_user = false
}

resource "sentry_project" "rotator" {
  organization = sentry_organization.neil.slug

  teams = [sentry_team.neil.slug]
  name  = "Rotator"
  slug  = "rotator"

  platform = "javascript-react-router"
}

resource "github_actions_secret" "rotator_sentry_org" {
  repository  = github_repository.rotator.name
  secret_name = "SENTRY_ORG"
  value       = sentry_organization.neil.slug
}

resource "github_actions_secret" "rotator_sentry_project" {
  repository  = github_repository.rotator.name
  secret_name = "SENTRY_PROJECT"
  value       = sentry_project.rotator.slug
}

resource "github_actions_secret" "rotator_sentry_auth_token" {
  repository  = github_repository.rotator.name
  secret_name = "SENTRY_AUTH_TOKEN"
  value       = var.sentry_auth_token
}

# The sst_github_deployment module's policy has no SQS, SNS, CloudWatch or IAM role actions, and its Lambda statement
# can't create the event source mapping that connects the Jobs queue to its consumer. This fills the gap for this app
# only. Everything SST creates is named "rotator-production-*", except SNS topics, which the AWS provider names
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
        Resource = "arn:aws:ssm:us-east-1:${data.aws_caller_identity.current.account_id}:parameter/rotator/production/*"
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
        Resource = "arn:aws:sqs:us-east-1:${data.aws_caller_identity.current.account_id}:rotator-production-*"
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
        Resource = "arn:aws:cloudwatch:us-east-1:${data.aws_caller_identity.current.account_id}:alarm:rotator-production-*"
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
            "lambda:FunctionArn" = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:rotator-production-*"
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
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/rotator-production-*"
      },
      {
        # SST attaches only the basic Lambda logging policy to its function roles
        Sid      = "AttachLambdaLoggingPolicy"
        Effect   = "Allow"
        Action   = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/rotator-production-*"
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
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/rotator-production-*"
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
        Resource = "arn:aws:scheduler:us-east-1:${data.aws_caller_identity.current.account_id}:schedule/default/rotator-production-*"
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
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:rotator-production-*"
      },
    ]
  })
}

# BETTER_AUTH_SECRET, which signs session cookies. These are the versions the app is given, current one first. To rotate,
# put a new number in front (say [2, 1]), apply, and deploy Rotator. The old secret is accepted for 7 more days.
locals {
  rotator_better_auth_secret_versions = [1]
}

resource "random_password" "rotator_better_auth" {
  for_each = toset([for version in local.rotator_better_auth_secret_versions : tostring(version)])

  length  = 48
  special = false
}

# When the version before each one stops being accepted: long enough after this one appears for every session cookie
# signed with the old secret to have been re-signed or to have expired
resource "time_offset" "rotator_better_auth_previous_expiry" {
  for_each = toset(keys(random_password.rotator_better_auth))

  offset_days = 7
}

resource "aws_ssm_parameter" "rotator_better_auth_secret" {
  name = "/rotator/production/BETTER_AUTH_SECRET"
  type = "SecureString"
  # The current secret, then each older one with when it expires, which the app enforces
  value = jsonencode({
    current = random_password.rotator_better_auth[tostring(local.rotator_better_auth_secret_versions[0])].result
    previous = [
      for index, version in local.rotator_better_auth_secret_versions : {
        secret    = random_password.rotator_better_auth[tostring(version)].result
        expiresAt = time_offset.rotator_better_auth_previous_expiry[tostring(local.rotator_better_auth_secret_versions[index - 1])].rfc3339
      } if index > 0
    ]
  })
}

# The rest of Rotator's production secrets, which its deploy reads from SSM (its sst.config.ts). These values come from
# elsewhere (Twilio and Intercode), so each is set by hand as /neil-terraform/rotator_<name, lowercase> and
# copied from there. To change one, change that parameter, apply, and deploy Rotator.
resource "aws_ssm_parameter" "rotator_copied_secret" {
  for_each = toset([
    "OAUTH2_CLIENT_ID",
    "OAUTH2_CLIENT_SECRET",
    "TWILIO_AUTH_TOKEN",
    "TWILIO_SID",
  ])

  name  = "/rotator/production/${each.key}"
  type  = "SecureString"
  value = local.secrets["rotator_${lower(each.key)}"]
}

data "sentry_key" "rotator" {
  organization = sentry_organization.neil.slug
  project      = sentry_project.rotator.slug
  first        = true
}

resource "aws_ssm_parameter" "rotator_sentry_dsn" {
  name  = "/rotator/production/SENTRY_DSN"
  type  = "SecureString"
  value = data.sentry_key.rotator.dsn["public"]
}

# The database itself and its grants are in databases.tf. The password that was already in use was imported rather than
# generated (tofu import random_password.rotator_production_db <password>). To rotate it, replace the random_password
# (tofu apply -replace=random_password.rotator_production_db), which takes effect immediately, while the app keeps the one
# it was deployed with: deploy Rotator straight after applying.
resource "random_password" "rotator_production_db" {
  length  = 32
  special = false

  # The imported password needn't match these, and mustn't be regenerated over it
  lifecycle {
    ignore_changes = [length, special]
  }
}

import {
  to = postgresql_role.rotator_production
  id = "rotator_production"
}

resource "postgresql_role" "rotator_production" {
  name     = "rotator_production"
  login    = true
  password = random_password.rotator_production_db.result

  # Only take over login/password; leave every other already-set attribute
  # exactly as it is so import can't reset something on the live role.
  lifecycle {
    prevent_destroy = true
    ignore_changes = [
      superuser,
      create_database,
      create_role,
      replication,
      bypass_row_level_security,
      inherit,
      connection_limit,
      search_path,
      valid_until,
      statement_timeout,
      roles,
      skip_reassign_owned,
      skip_drop_role,
    ]
  }
}

# The parameter was one of the copied secrets above until its value was generated here
moved {
  from = aws_ssm_parameter.rotator_copied_secret["DATABASE_URL"]
  to   = aws_ssm_parameter.rotator_database_url
}

resource "aws_ssm_parameter" "rotator_database_url" {
  name  = "/rotator/production/DATABASE_URL"
  type  = "SecureString"
  value = "postgres://${postgresql_role.rotator_production.name}:${random_password.rotator_production_db.result}@${module.shared_infrastructure.production_db_endpoint}/${postgresql_database.production["rotator_production"].name}?sslrootcert=rds-global-bundle.pem"
}
