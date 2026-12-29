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
