variable "sentry_auth_token" {
  type      = string
  sensitive = true
  default   = null
}

provider "sentry" {
  token = var.sentry_auth_token
}

resource "sentry_organization" "neil" {
  name = "NEIL"
  slug = "neinteractiveliterature"

  agree_terms = true
}

resource "sentry_team" "neil" {
  organization = sentry_organization.neil.slug

  name = "new-england-interactive-literature-team"
  slug = "new-england-interactive-literature-team"
}
