locals {
  # Production keeps the app's plain name, and every other stage adds its own
  app_name = var.stage == "production" ? "game-wrap" : "game-wrap-${var.stage}"
}

module "gamewrap_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=${var.neil_modules_ref}"

  app_name              = local.app_name
  resource_name_pattern = "game-wrap-${var.stage}-*"
  cloudflare_account_id = var.cloudflare_account_id
  github_repository = {
    name      = var.github.name
    full_name = var.github.full_name
  }
  oidc_provider_arn         = var.github.oidc_provider_arn
  writable_cloudflare_zones = var.writable_cloudflare_zones

  set_github_secrets = var.github.set_secrets
}
