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

# The website's database role. It predates Terraform management (only its
# database is imported in databases.tf), so import it and take over just the
# password, like intercode_production does. The password is also an SST secret
# on the website (DATABASE_URL); Terraform cannot write that, so after changing
# it here set the secret from the output below and redeploy the site.
resource "random_password" "www_interactiveliterature_org_production_db" {
  length  = 32
  special = false
}

resource "postgresql_role" "www_interactiveliterature_org_production" {
  name     = "www_interactiveliterature_org_production"
  login    = true
  password = random_password.www_interactiveliterature_org_production_db.result

  # Only take over login/password; leave every other already-set attribute
  # exactly as it is so import can't reset something on the live role.
  lifecycle {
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

resource "postgresql_database" "app" {
  name  = "www_interactiveliterature_org_production"
  owner = postgresql_role.www_interactiveliterature_org_production.name

  lifecycle {
    prevent_destroy = true
  }
}

# CREATE is for the drizzle migrator, which runs CREATE SCHEMA IF NOT EXISTS "drizzle" on every deploy
resource "postgresql_grant" "connect" {
  for_each = {
    (postgresql_role.www_interactiveliterature_org_production.name) = ["CONNECT", "CREATE", "TEMPORARY"]
    neiladmin                                                       = ["CONNECT"]
  }

  database    = postgresql_database.app.name
  role        = each.key
  object_type = "database"
  privileges  = each.value
}

# Postgres grants CONNECT on every database to PUBLIC by default
resource "postgresql_grant" "public_revoke" {
  database    = postgresql_database.app.name
  role        = "public"
  object_type = "database"
  privileges  = []

  depends_on = [postgresql_grant.connect]
}
