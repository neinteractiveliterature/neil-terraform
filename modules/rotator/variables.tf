variable "neil_modules_ref" {
  description = "The ref to use for neil-terraform-modules."
  type        = string
  const       = true
}

variable "cloudflare_account_id" {
  description = "The ID of the Cloudflare account that owns the domains."
  type        = string
}

variable "secrets" {
  type = map(string)
}

variable "stage" {
  description = "The SST stage this deploys, which tells this deployment's resources apart from any other's."
  type        = string
}

variable "github" {
  description = "The repository that deploys to this deployment."
  type = object({
    name              = string
    full_name         = string
    oidc_provider_arn = string
    # Whether to set the repository's Actions secrets. Only one deployment per repository can, since they share names.
    set_secrets = bool
  })
}

variable "writable_cloudflare_zones" {
  description = "The IDs of the Cloudflare zones that deploys may write to."
  type        = list(string)
}

variable "database" {
  type = object({
    name            = string
    endpoint        = string
    prevent_destroy = optional(bool, true)
  })
}

variable "sentry" {
  description = "The Sentry project to create for the app's errors."
  type = object({
    organization  = string
    team          = string
    project_name  = string
    project_slug  = string
    release_token = string
  })
}
