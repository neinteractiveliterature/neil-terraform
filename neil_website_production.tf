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

  secrets = {
    AKISMET_API_KEY     = local.secrets["neil_website_akismet_api_key"]
    GITHUB_OAUTH_SECRET = local.secrets["neil_website_github_oauth_secret"]
  }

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
