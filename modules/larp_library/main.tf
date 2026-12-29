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

locals {
  larp_library_domains = toset([
    "library.interactiveliterature.org",
    "www.larplibrary.org"
  ])

  larp_library_cors_allowed_origins = [for domain in local.larp_library_domains : "https://${domain}"]
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "larp_library" {
  bucket = "larp-library-production"
}

resource "aws_s3_bucket_acl" "larp_library" {
  bucket = aws_s3_bucket.larp_library.bucket
  acl    = "private"
}

resource "aws_s3_bucket_cors_configuration" "larp_library" {
  bucket = aws_s3_bucket.larp_library.bucket

  cors_rule {
    allowed_headers = ["Authorization"]
    allowed_methods = ["GET"]
    allowed_origins = ["*"]
    expose_headers  = []
    max_age_seconds = 3000
  }

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["PUT", "POST", "DELETE", "GET"]
    allowed_origins = concat(
      ["https://larp-library.herokuapp.com"],
      local.larp_library_cors_allowed_origins
    )
    expose_headers  = ["ETag"]
    max_age_seconds = 0
  }
}

resource "aws_iam_group" "larp_library" {
  name = "larp-library"
}

resource "aws_iam_group_policy" "larp_library_s3" {
  name  = "larp-library-s3"
  group = aws_iam_group.larp_library.name

  policy = <<-EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "BackupFolderAccess",
      "Effect": "Allow",
      "Action": [
        "s3:GetObjectVersion",
        "s3:DeleteObjectVersion",
        "s3:DeleteObject",
        "s3:GetObject",
        "s3:GetObjectAcl",
        "s3:PutObject",
        "s3:PutObjectAcl",
        "s3:RestoreObject"
      ],
      "Resource": [
        "arn:aws:s3:::${aws_s3_bucket.larp_library.bucket}/*"
      ]
    },
    {
      "Sid": "BucketLevelAccess",
      "Effect": "Allow",
      "Action": [
        "s3:GetBucketLocation",
        "s3:ListAllMyBuckets",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::*"
      ]
    },
    {
      "Sid": "SesAccess",
      "Effect":"Allow",
      "Action":"ses:SendRawEmail",
      "Resource":"*"
    }
  ]
}
  EOF
}

resource "aws_iam_user" "larp_library" {
  name = "larp-library"
}

resource "aws_iam_user_group_membership" "larp_library" {
  user   = aws_iam_user.larp_library.name
  groups = [aws_iam_group.larp_library.name]
}

resource "aws_iam_access_key" "larp_library" {
  user = aws_iam_user.larp_library.name
}

resource "cloudflare_dns_record" "assets_larplibrary_org" {
  zone_id = var.larplibrary_org_zone_id
  name    = "assets.larplibrary.org"
  type    = "CNAME"
  content = module.assets_larplibrary_org_cloudfront.cloudfront_distribution.domain_name
  ttl     = 1
}

module "assets_larplibrary_org_cloudfront" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudfront_with_acm?ref=${var.neil_modules_ref}"

  domain_name              = "assets.larplibrary.org"
  origin_id                = "larplibrary"
  origin_domain_name       = "www.larplibrary.org"
  origin_protocol_policy   = "https-only"
  add_security_headers_arn = var.add_security_headers_arn
  zone_id                  = var.larplibrary_org_zone_id
  compress                 = true
}

resource "github_repository" "larp_library" {
  name        = "larp_library"
  description = "A site for hosting free-to-run larps"

  allow_auto_merge       = true
  delete_branch_on_merge = true
  has_issues             = true
  has_projects           = true
  has_wiki               = true
}

resource "github_repository_vulnerability_alerts" "larp_library" {
  repository = github_repository.larp_library.name
}

resource "github_actions_secret" "larp_library_fly_api_token" {
  repository  = github_repository.larp_library.id
  secret_name = "FLY_API_TOKEN"
  value       = var.fly_api_token
}

# Deploys the app with SST (see the larp_library repo's sst.config.ts and release workflow), the way rotator and gamewrap
# are deployed. This creates the deploy role the release workflow assumes and the AWS_OIDC_ROLE / CLOUDFLARE_* secrets it
# reads. "library.interactiveliterature.org" redirects to the app, so SST needs to write that zone as well as larplibrary.org.
module "larp_library_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = "larp-library"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = github_repository.larp_library.name
    full_name = github_repository.larp_library.full_name
  }
  oidc_provider_arn = var.github_oidc_provider_arn
  writable_cloudflare_zones = [
    var.larplibrary_org_zone_id,
    var.interactiveliterature_org_zone_id,
  ]
}

resource "sentry_project" "larp_library" {
  organization = var.sentry.organization

  teams    = [var.sentry.team]
  name     = "Larp Library"
  slug     = var.sentry.project_slug
  platform = "ruby-rails"
}

resource "github_actions_secret" "larp_library_sentry_org" {
  repository  = github_repository.larp_library.name
  secret_name = "SENTRY_ORG"
  value       = var.sentry.organization
}

resource "github_actions_secret" "larp_library_sentry_project" {
  repository  = github_repository.larp_library.name
  secret_name = "SENTRY_PROJECT"
  value       = sentry_project.larp_library.slug
}

resource "github_actions_secret" "larp_library_sentry_auth_token" {
  repository  = github_repository.larp_library.name
  secret_name = "SENTRY_AUTH_TOKEN"
  value       = var.sentry.release_token
}

data "sentry_all_keys" "larp_library" {
  organization = var.sentry.organization
  project      = sentry_project.larp_library.slug
}

# The deploy role's own S3 statement is scoped to "larp-library-production-*", which doesn't match this bucket (it has no
# suffix). SST imports the bucket rather than creating it, so the role needs to read its configuration. Read-only: the
# bucket itself stays managed here.
resource "aws_iam_role_policy" "larp_library_deploy_read_uploads_bucket" {
  name = "read-uploads-bucket"
  role = reverse(split("/", module.larp_library_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadUploadsBucketConfiguration"
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:ListTagsForResource",
          "s3:GetBucketTagging",
          "s3:GetBucketPolicy",
          "s3:GetBucketAcl",
          "s3:GetBucketCORS",
          "s3:GetBucketWebsite",
          "s3:GetBucketVersioning",
          "s3:GetAccelerateConfiguration",
          "s3:GetBucketRequestPayment",
          "s3:GetBucketLogging",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "s3:GetEncryptionConfiguration",
          "s3:GetBucketObjectLockConfiguration",
          "s3:GetBucketPublicAccessBlock",
        ]
        Resource = aws_s3_bucket.larp_library.arn
      }
    ]
  })
}

# BETTER_AUTH_SECRET, which signs session cookies. Version 1 is the secret that was
# set with `sst secret set`, imported rather than generated (scripts/import-larp-library-better-auth-secret.sh). To rotate, put a new number in front of
# secret_versions (say [2, 1]), apply, and deploy Larp Library. The old secret is accepted for 7 more days, long enough for
# every session cookie signed with it to have been re-signed or to have expired.
module "larp_library_better_auth_secret" {
  source = "../versioned_secret"

  secret_versions = [1]
}

resource "aws_ssm_parameter" "larp_library_better_auth_secret" {
  name = "/larp-library/production/BETTER_AUTH_SECRET"
  type = "SecureString"
  # The current secret, then each older one with when it expires, which the app enforces
  value = jsonencode({
    current  = module.larp_library_better_auth_secret.current
    previous = [for old in module.larp_library_better_auth_secret.previous : { secret = old.secret, expiresAt = old.expires_at }]
  })
}

resource "aws_ssm_parameter" "larp_library_secret" {
  for_each = var.secrets

  name  = "/larp-library/production/${each.key}"
  type  = "SecureString"
  value = each.value
}

# To rotate the password Larp Library connects with, follow docs/rotating-database-passwords.md.
module "larp_library_database" {
  source = "../postgres_database"

  name = "larp_library_production"
  # CREATE is for the drizzle migrator, which runs CREATE SCHEMA IF NOT EXISTS "drizzle" on every deploy
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

# The parameter was one of the copied secrets above until its value was generated here
moved {
  from = aws_ssm_parameter.larp_library_copied_secret["DATABASE_URL"]
  to   = aws_ssm_parameter.larp_library_database_url
}

resource "aws_ssm_parameter" "larp_library_database_url" {
  name  = "/larp-library/production/DATABASE_URL"
  type  = "SecureString"
  value = "postgres://${module.larp_library_database.role_name}:${urlencode(module.larp_library_database.password)}@${var.database_endpoint}/${module.larp_library_database.name}?sslmode=require"
}

# The sst_github_deployment module's policy has no IAM role actions and a log-group statement that doesn't match how the
# AWS provider reads log groups, so it can't deploy a stack that creates its own Lambda functions (the web function and
# the migrator). This fills the gap for this app only. Everything SST creates is named "larp-lib*-production-*" (it
# shortens "larp-library" to "larp-lib" in S3 bucket names).
#
# The actions are the ones CloudTrail showed the role using in the first successful deploy, plus the update and delete
# counterparts of the ones it creates, which later deploys and teardowns need. CloudFront, ACM and SSM access comes from
# the module's own policy.
resource "aws_iam_role_policy" "larp_library_deploy_sst_resources" {
  name = "sst-resources"
  role = reverse(split("/", module.larp_library_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # The secrets sst.config.ts reads at deploy time. They're encrypted with SSM's own key, which needs no KMS grant.
        Sid      = "ReadApplicationSecrets"
        Effect   = "Allow"
        Action   = "ssm:GetParameter"
        Resource = "arn:aws:ssm:us-east-1:${data.aws_caller_identity.current.account_id}:parameter/larp-library/production/*"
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
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/larp-lib*-production-*"
      },
      {
        # SST attaches only the basic Lambda logging policy to its function roles
        Sid      = "AttachLambdaLoggingPolicy"
        Effect   = "Allow"
        Action   = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
        Resource = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/larp-lib*-production-*"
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
        Resource = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/larp-lib*-production-*"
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
          "lambda:PutFunctionConcurrency",
          "lambda:DeleteFunctionConcurrency",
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
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:larp-lib*-production-*"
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
        Resource = "arn:aws:s3:::larp-lib*-production-*"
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
        Resource = "arn:aws:s3:::larp-lib*-production-*/*"
      },
    ]
  })
}
