terraform {
  required_providers {
    archive = {
      source = "hashicorp/archive"
    }
    aws = {
      source = "hashicorp/aws"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "5.30.0"
    }
    github = {
      source = "integrations/github"
    }
    sentry = {
      source  = "jianyuan/sentry"
      version = "0.20.1"
    }
    null = {
      source = "hashicorp/null"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "1.27.0"
    }
    stripe = {
      source  = "stripe/stripe"
      version = "0.4.0"
    }
    twilio = {
      source  = "RJPearson94/twilio"
      version = "0.27.1"
    }
  }
  required_version = ">= 1.6"
}

# Personal credentials tied to an individual's own account (unscoped Cloudflare
# Global API Key, personal Sentry token) stay in secrets.auto.tfvars rather
# than SSM, so they aren't broadly readable by every AWS admin.

module "shared_infrastructure" {
  source = "./modules/shared_infrastructure"

  db_alarms_sns_topic_arn          = module.intercode_production.alarm_sns_topic_arn
  sms_alarm_topic_arns             = [module.intercode_production.alarm_sns_topic_arn]
  ecs_cluster_alarms_sns_topic_arn = module.intercode_production.alarm_sns_topic_arn
  twilio_account_sid               = local.secrets["neil_terraform_twilio_account_sid"]

  production_ecs_cluster_ingress = {
    default = {
      certificate_key  = "neilhosting.net"
      target_group_arn = module.intercode_production.lb_target_group_arn
    }

    certificates = module.intercode_production.certificate_arns

    rules = {
      # Everything else on the listener goes to Intercode. The *.interactiveliterature.org certificate covers this hostname.
      listmonk = {
        priority         = 10
        hostnames        = ["listmonk.interactiveliterature.org"]
        target_group_arn = module.listmonk_production.lb_target_group_arn
      }
    }
  }
}

module "managed_domains" {
  source = "./modules/managed_domains"

  neil_modules_ref                            = local.neil_modules_ref
  cloudflare_account_id                       = cloudflare_account.neil.id
  production_lb_dns_name                      = module.shared_infrastructure.production_lb_dns_name
  forwardemail_verification_records_by_domain = module.forwardemail_receiving.verification_records_by_domain
  add_security_headers_arn                    = aws_lambda_function.addSecurityHeaders.qualified_arn
  aws_profile                                 = var.aws_profile
}

module "infrastructure_repo" {
  source = "./modules/infrastructure_repo"

  name                    = "neil-terraform"
  state_bucket_arn        = aws_s3_bucket.neil-terraform-state.arn
  plan_reviewer_username  = "nbudin"
  oidc_provider_arn       = module.github-oidc.oidc_provider_arn
  db_instance_resource_id = module.shared_infrastructure.production_db_resource_id
}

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

module "neil_website_production" {
  source = "./modules/neil_website"

  neil_modules_ref      = local.neil_modules_ref
  cloudflare_account_id = cloudflare_account.neil.id

  stage                     = "production"
  writable_cloudflare_zones = [module.managed_domains.interactiveliterature_org.id]

  github = {
    name              = github_repository.www_interactiveliterature_org.name
    full_name         = github_repository.www_interactiveliterature_org.full_name
    oidc_provider_arn = module.github-oidc.oidc_provider_arn
    set_secrets       = true
  }

  database = {
    name     = "www_interactiveliterature_org_production"
    endpoint = module.shared_infrastructure.production_db_endpoint
  }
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

module "larp_library_production" {
  source = "./modules/larp_library"

  neil_modules_ref         = local.neil_modules_ref
  cloudflare_account_id    = cloudflare_account.neil.id
  fly_api_token            = local.secrets["larp_library_fly_api_token"]
  add_security_headers_arn = aws_lambda_function.addSecurityHeaders.qualified_arn

  sentry = {
    organization  = sentry_organization.neil.slug
    team          = sentry_team.neil.slug
    project_name  = "Larp Library"
    project_slug  = "larp-library"
    release_token = var.sentry_auth_token
  }

  secrets = {
    INTERCODE_APP_ID     = local.secrets["larp_library_intercode_app_id"]
    INTERCODE_APP_SECRET = local.secrets["larp_library_intercode_app_secret"]
  }

  stage = "production"
  writable_cloudflare_zones = [
    module.managed_domains.larplibrary_org.id,
    module.managed_domains.interactiveliterature_org.id,
  ]

  github = {
    name              = github_repository.larp_library.name
    full_name         = github_repository.larp_library.full_name
    oidc_provider_arn = module.github-oidc.oidc_provider_arn
    set_secrets       = true
  }

  database = {
    name     = "larp_library_production"
    endpoint = module.shared_infrastructure.production_db_endpoint
  }

  uploads_bucket_name = "larp-library-production"
  web_hosts           = ["library.interactiveliterature.org", "www.larplibrary.org"]
  extra_cors_origins  = ["https://larp-library.herokuapp.com"]

  assets = {
    host               = "assets.larplibrary.org"
    origin_domain_name = "www.larplibrary.org"
    cloudflare_zone_id = module.managed_domains.larplibrary_org.id
  }
}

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

module "rotator_production" {
  source = "./modules/rotator"

  neil_modules_ref      = local.neil_modules_ref
  cloudflare_account_id = cloudflare_account.neil.id

  sentry = {
    organization  = sentry_organization.neil.slug
    team          = sentry_team.neil.slug
    project_name  = "Rotator"
    project_slug  = "rotator"
    release_token = var.sentry_auth_token
  }

  secrets = {
    OAUTH2_CLIENT_ID     = local.secrets["rotator_oauth2_client_id"]
    OAUTH2_CLIENT_SECRET = local.secrets["rotator_oauth2_client_secret"]
    TWILIO_AUTH_TOKEN    = local.secrets["rotator_twilio_auth_token"]
    TWILIO_SID           = local.secrets["rotator_twilio_sid"]
  }

  stage                     = "production"
  writable_cloudflare_zones = [module.managed_domains.interactiveliterature_org.id]

  github = {
    name              = github_repository.rotator.name
    full_name         = github_repository.rotator.full_name
    oidc_provider_arn = module.github-oidc.oidc_provider_arn
    set_secrets       = true
  }

  database = {
    name     = "rotator_production"
    endpoint = module.shared_infrastructure.production_db_endpoint
  }
}

resource "github_repository" "game_wrap" {
  name             = "game_wrap"
  description      = "The web site for Game Wrap"
  allow_auto_merge = true
  has_issues       = true
  has_projects     = true
  has_wiki         = true
}

resource "github_repository_vulnerability_alerts" "game_wrap" {
  repository = github_repository.game_wrap.name
}

module "game_wrap_production" {
  source = "./modules/game_wrap"

  neil_modules_ref      = local.neil_modules_ref
  cloudflare_account_id = cloudflare_account.neil.id

  stage                     = "production"
  writable_cloudflare_zones = [module.managed_domains.interactiveliterature_org.id]

  github = {
    name              = github_repository.game_wrap.name
    full_name         = github_repository.game_wrap.full_name
    oidc_provider_arn = module.github-oidc.oidc_provider_arn
    set_secrets       = true
  }
}

module "listmonk_production" {
  source = "./modules/listmonk"

  name                       = "listmonk-production"
  iam_name_prefix            = "listmonk-ecs"
  listmonk_image             = "listmonk/listmonk:v6.1.0"
  s3_bucket_name             = "neil-listmonk-production"
  ssm_parameter_prefix       = "/listmonk_production/"
  ecs_cluster_id             = module.shared_infrastructure.production_ecs_cluster_id
  ecs_capacity_provider_name = module.shared_infrastructure.ecs_capacity_provider_name
  vpc_id                     = module.shared_infrastructure.vpc_id
  db_host                    = module.shared_infrastructure.production_db_address
  db_port                    = module.shared_infrastructure.production_db_port
  db_name                    = "listmonk_production"
  db_user                    = "listmonk_production"
}

# Set as SST secrets on the website by hand
output "www_interactiveliterature_org_production_database_url" {
  sensitive = true
  value     = module.neil_website_production.database_url
}

output "www_interactiveliterature_org_smtp_url" {
  sensitive = true
  value     = module.neil_website_production.smtp_url
}
