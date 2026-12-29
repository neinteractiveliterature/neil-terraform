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
