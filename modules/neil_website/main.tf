terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    github = {
      source = "integrations/github"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  # Production keeps the app's plain name, and every other stage adds its own
  app_name = var.stage == "production" ? "neil-website" : "neil-website-${var.stage}"
}

module "www_interactiveliterature_org_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = local.app_name
  resource_name_pattern = "neil-website-${var.stage}-*"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = var.github.name
    full_name = var.github.full_name
  }
  oidc_provider_arn         = var.github.oidc_provider_arn
  writable_cloudflare_zones = var.writable_cloudflare_zones

  set_github_secrets = var.github.set_secrets
}

# The website limits its server function's concurrency, which the module's policy doesn't allow. The function's name is
# truncated to "neil-websit-…".
resource "aws_iam_role_policy" "www_interactiveliterature_org_deploy_concurrency" {
  name = "function-concurrency"
  role = reverse(split("/", module.www_interactiveliterature_org_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageFunctionConcurrency"
        Effect = "Allow"
        Action = [
          "lambda:PutFunctionConcurrency",
          "lambda:DeleteFunctionConcurrency",
        ]
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:neil-websit*"
      },
    ]
  })
}

# The sst_github_deployment module's policy can create most of what SST does but can't read all of it back, which
# deploys that change existing resources need. Everything SST creates is named "neil-websit*-<stage>-*" (it shortens
# "neil-website" in some function and log group names).
resource "aws_iam_role_policy" "www_interactiveliterature_org_deploy_sst_resources" {
  name = "sst-resources"
  role = reverse(split("/", module.www_interactiveliterature_org_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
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
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/neil-websit*-${var.stage}-*"
      },
      {
        # SST attaches only the basic Lambda logging policy to its function roles
        Sid    = "AttachLambdaLoggingPolicy"
        Effect = "Allow"
        Action = [
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
        ]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/neil-websit*-${var.stage}-*"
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
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/neil-websit*-${var.stage}-*"
      },
      {
        # The provider reads a log group by listing them, which is only authorized against this resource
        Sid      = "FindLogGroups"
        Effect   = "Allow"
        Action   = "logs:DescribeLogGroups"
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group::log-stream:"
      },
      {
        Sid    = "ManageApplicationFunctions"
        Effect = "Allow"
        Action = [
          "lambda:CreateFunction",
          "lambda:DeleteFunction",
          "lambda:GetFunction",
          "lambda:GetFunctionCodeSigningConfig",
          "lambda:ListVersionsByFunction",
          "lambda:UpdateFunctionCode",
          "lambda:UpdateFunctionConfiguration",
          "lambda:InvokeFunction",
          "lambda:AddPermission",
          "lambda:RemovePermission",
          "lambda:GetPolicy",
          "lambda:CreateFunctionUrlConfig",
          "lambda:GetFunctionUrlConfig",
          "lambda:UpdateFunctionUrlConfig",
          "lambda:DeleteFunctionUrlConfig",
          "lambda:TagResource",
          "lambda:UntagResource",
          "lambda:ListTags",
        ]
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:neil-websit*-${var.stage}-*"
      },
      {
        Sid    = "ManageApplicationBuckets"
        Effect = "Allow"
        Action = [
          "s3:CreateBucket",
          "s3:DeleteBucket",
          "s3:PutBucketCORS",
          "s3:PutBucketPolicy",
          "s3:DeleteBucketPolicy",
          "s3:PutBucketPublicAccessBlock",
          "s3:PutBucketWebsite",
          "s3:DeleteBucketWebsite",
          "s3:PutBucketTagging",
          "s3:GetBucket*",
          "s3:GetAccelerateConfiguration",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:ListBucket",
          "s3:ListTagsForResource",
        ]
        Resource = "arn:aws:s3:::neil-websit*-${var.stage}-*"
      },
      {
        Sid    = "ManageApplicationBucketObjects"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectTagging",
          "s3:PutObject",
          "s3:PutObjectTagging",
          "s3:DeleteObject",
        ]
        Resource = "arn:aws:s3:::neil-websit*-${var.stage}-*/*"
      },
    ]
  })
}

# The website's database
module "database" {
  source = "../postgres_database"

  name            = var.database.name
  prevent_destroy = var.database.prevent_destroy
  # CREATE is for the drizzle migrator, which runs CREATE SCHEMA IF NOT EXISTS "drizzle" on every deploy
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

# The secrets the website's sst.config.ts reads at deploy time. They're encrypted with SSM's own key, which needs no KMS
# grant.
resource "aws_iam_role_policy" "www_interactiveliterature_org_deploy_secrets" {
  name = "application-secrets"
  role = reverse(split("/", module.www_interactiveliterature_org_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadApplicationSecrets"
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = "arn:aws:ssm:us-east-1:${data.aws_caller_identity.current.account_id}:parameter/neil-website/${var.stage}/*"
      },
    ]
  })
}

resource "aws_ssm_parameter" "neil_website_secret" {
  for_each = var.secrets

  name  = "/neil-website/${var.stage}/${each.key}"
  type  = "SecureString"
  value = each.value
}

# The RDS CA bundle ships with the migrator in drizzle/
resource "aws_ssm_parameter" "neil_website_database_url" {
  name  = "/neil-website/${var.stage}/DATABASE_URL"
  type  = "SecureString"
  value = "postgres://${module.database.role_name}:${module.database.password}@${var.database.endpoint}/${module.database.name}?sslrootcert=drizzle/rds-global-bundle.pem"
}

resource "aws_ssm_parameter" "neil_website_smtp_url" {
  name  = "/neil-website/${var.stage}/SMTP_URL"
  type  = "SecureString"
  value = module.www_interactiveliterature_org_sst_github_deployment.smtp_url
}
