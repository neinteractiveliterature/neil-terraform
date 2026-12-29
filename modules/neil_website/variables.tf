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

variable "interactiveliterature_org_zone_id" {
  type = string
}

variable "database_endpoint" {
  description = "Host and port of the Postgres server that the website's database is on."
  type        = string
}
