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
