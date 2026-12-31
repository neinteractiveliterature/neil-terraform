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

  neil_modules_ref           = local.neil_modules_ref
  cloudflare_account_id      = cloudflare_account.neil.id
  fly_api_token              = local.secrets["larp_library_fly_api_token"]
  security_headers_policy_id = aws_cloudfront_response_headers_policy.security_headers.id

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
