variable "intercode_ref" {
  type  = string
  const = true
}

variable "neil_modules_ref" {
  type  = string
  const = true
}

variable "cloudflare_account_id" {
  type = string
}

variable "github_repo_name" {
  type = string
}

variable "github_repo_full_name" {
  type = string
}

variable "github_oidc_provider_arn" {
  type = string
}

variable "alarm_email_destinations" {
  type = set(string)
}

variable "database_instance" {
  type = object({
    endpoint    = string
    resource_id = string
  })
}

variable "vpc_id" {
  type = string
}

variable "cloudflare_zone_id" {
  type = string
}

variable "sentry_organization" {
  type = string
}

variable "sentry_team" {
  type = string
}

variable "sentry_release_token" {
  type      = string
  sensitive = true
}

variable "load_balancer_enabled" {
  description = "Whether staging has its load balancer and the names that point at it. Nothing can reach staging without them."
  type        = bool
}

variable "add_security_headers_arn" {
  type = string
}
