resource "sentry_project" "intercode" {
  organization = var.sentry.organization

  teams    = [var.sentry.team]
  name     = var.sentry.project_slug
  slug     = var.sentry.project_slug
  platform = "ruby-rails"
}

# Drops errors that visitors' browser extensions throw on our pages, such as MetaMask failing to connect
resource "sentry_project_inbound_data_filter" "browser_extensions" {
  organization = var.sentry.organization
  project      = sentry_project.intercode.id
  filter_id    = "browser-extensions"
  active       = true
}

# Writes the app's Sentry settings to SSM
module "sentry" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${var.intercode_ref}.tar.gz//intercode-${var.intercode_ref}/terraform/modules/sentry"

  ssm_name     = var.name
  organization = var.sentry.organization
  # The id is the slug, but unknown until the project exists, which puts off reading its keys until then
  project              = sentry_project.intercode.id
  release_token        = var.sentry.release_token
  traces_sample_rate   = "1.0"
  profiles_sample_rate = "1.0"
}
