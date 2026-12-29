variable "neil_modules_ref" {
  description = "The ref to use for neil-terraform-modules."
  type        = string
  const       = true
}

variable "cloudflare_account_id" {
  description = "The ID of the Cloudflare account that owns the domains."
  type        = string
}

variable "github_oidc_provider_arn" {
  type = string
}

variable "add_security_headers_arn" {
  type = string
}

variable "interactiveliterature_org_zone_id" {
  type = string
}

variable "larplibrary_org_zone_id" {
  type = string
}

variable "sentry" {
  description = "The Sentry project to create for the app's errors."
  type = object({
    organization  = string
    team          = string
    project_slug  = string
    release_token = string
  })
}

variable "database_endpoint" {
  type = string
}

variable "fly_api_token" {
  type = string
}

variable "secrets" {
  type = map(string)
}
