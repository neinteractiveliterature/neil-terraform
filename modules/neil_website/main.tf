terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    github = {
      source = "integrations/github"
    }
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

resource "github_repository" "www_interactiveliterature_org" {
  name         = "www.interactiveliterature.org"
  description  = "The web site for NEIL"
  has_issues   = true
  has_projects = true
  has_wiki     = false
}

resource "github_repository_vulnerability_alerts" "www_interactiveliterature_org" {
  repository = github_repository.www_interactiveliterature_org.name
}

module "www_interactiveliterature_org_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = "neil-website"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = github_repository.www_interactiveliterature_org.name
    full_name = github_repository.www_interactiveliterature_org.full_name
  }
  oidc_provider_arn         = var.github_oidc_provider_arn
  writable_cloudflare_zones = [var.interactiveliterature_org_zone_id]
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

output "www_interactiveliterature_org_smtp_url" {
  sensitive = true
  value     = module.www_interactiveliterature_org_sst_github_deployment.smtp_url
}

# The website's database. Its password is also an SST secret on the website (DATABASE_URL); Terraform cannot write that,
# so after changing it here set the secret from the database URL output and redeploy the site.
module "database" {
  source = "../postgres_database"

  name = "www_interactiveliterature_org_production"
  # CREATE is for the drizzle migrator, which runs CREATE SCHEMA IF NOT EXISTS "drizzle" on every deploy
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}
