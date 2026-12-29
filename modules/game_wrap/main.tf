terraform {
  required_providers {
    github = {
      source = "integrations/github"
    }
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

module "gamewrap_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = "game-wrap"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = github_repository.game_wrap.name
    full_name = github_repository.game_wrap.full_name
  }
  oidc_provider_arn         = var.github_oidc_provider_arn
  writable_cloudflare_zones = [var.interactiveliterature_org_zone_id]
}
