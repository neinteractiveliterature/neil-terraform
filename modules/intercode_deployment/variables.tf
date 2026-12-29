variable "name" {
  description = "Prefix for the task families, services, log group and SSM path, e.g. intercode_production."
  type        = string
}

variable "intercode_ref" {
  description = "The ref to use for Intercode's vended OpenTofu modules."
  type        = string
  const       = true
}

variable "neil_modules_ref" {
  description = "The ref to use for neil-terraform-modules."
  type        = string
  const       = true
}

variable "intercode_host" {
  description = "The root site hostname."
  type        = string
}

variable "github_oidc_provider_arn" {
  type        = string
  description = "The ARN of the Github OpenID Connect provider."
}

variable "assets_cloudflare_zone_id" {
  type        = string
  description = "The ID of the Cloudflare zone the assets domain name is on."
}

variable "assets_bucket_name" {
  type        = string
  description = "The S3 bucket name to use for frontend assets."
}

variable "assets_host" {
  type        = string
  description = "The host name to use for frontend assets.  This will be backed by an S3 bucket."
}

variable "github_repo_name" {
  type        = string
  description = "The name of the same repo without its owner, which is what the GitHub provider takes."
}

variable "github_repo_full_name" {
  type        = string
  description = "The full name (owner/repo_name) of the Github repo that deploys to the assets bucket."
}

variable "github_variables_enabled" {
  type        = bool
  description = "Whether to set the repository's Actions variables. Only one deployment per repository can, since they share names."
}

variable "iam_name_prefix" {
  type = string
}

variable "image" {
  type    = string
  default = "ghcr.io/neinteractiveliterature/intercode:latest"
}

variable "cluster_id" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "capacity_provider_name" {
  type = string
}

# Every parameter under this path becomes an environment variable of the same name, except the ones left out below.
# A parameter added later reaches the app at the next apply.
variable "ssm_path" {
  type = string
}

variable "omitted_parameters" {
  type    = list(string)
  default = []
}

variable "extra_environment" {
  type    = map(string)
  default = {}
}

variable "autoscaling" {
  type = bool
}

variable "web_count" {
  type = number
}

variable "worker_count" {
  type = number
}

variable "triggers" {
  type = map(string)
}

variable "db_user" {
  type = string
}

variable "db_connection_limit" {
  type        = number
  default     = -1
  description = "Set when the role is created; later changes are ignored. -1 means no limit."
}

variable "cloudwatch_log_group" {
  type        = string
  description = "The app's CLOUDWATCH_LOG_GROUP setting."
}

variable "db_name" {
  type = string
}

variable "db_endpoint" {
  type = string
}

variable "db_resource_id" {
  type = string
}

variable "cloudflare_account_id" {
  type = string
}

variable "turnstile_domains" {
  type = list(string)
}

variable "ingress" {
  type = object({
    # null when there is no load balancer, which also leaves out its alarms
    load_balancer = object({
      arn        = string
      arn_suffix = string
    })
    managed_certificates = map(object({
      zone_id = string
      names   = list(string)
    }))
    external_certificates                  = list(string)
    external_certificates_issued           = list(string)
    validation_records_published_elsewhere = list(string)
  })
}

variable "vpc_id" {
  type = string
}

variable "ecs" {
  type = object({
    cluster_arn  = string
    cluster_name = string
  })
}

variable "twilio" {
  type = object({
    account_sid = string
    auth_token  = string
    sms_number  = string
  })

  nullable = true
  default  = null
}

variable "stripe" {
  type = object({
    publishable_key = string
    secret_key      = string
  })
  nullable = true
  default  = null
}

variable "add_security_headers_arn" {
  type = string
}

variable "alarm_email_destinations" {
  type = list(string)
}

variable "uploads" {
  type = object({
    bucket_name        = string
    domain_name        = string
    cloudflare_zone_id = string
  })
}

variable "ses_configuration_set" {
  type     = string
  nullable = true
  default  = null
}
