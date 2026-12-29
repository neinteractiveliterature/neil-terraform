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

variable "iam_name_prefix" {
  description = "The prefix to use for managed IAM roles for the app (e.g. PREFIX-deploy, PREFIX-task, PREFIX-execution)."
  type        = string
}

variable "ssm_path" {
  description = "The prefix to use for the SSM variables that set Intercode's environment variables."
  type        = string
}

variable "cloudwatch_log_group" {
  type        = string
  description = "The app's CLOUDWATCH_LOG_GROUP setting."
}

variable "alarm_email_destinations" {
  description = "The email addresses to send alarms to."
  type        = list(string)
}

variable "add_security_headers_arn" {
  type = string
}

variable "turnstile" {
  type = object({
    cloudflare_account_id = string
    domains               = list(string)
  })
  nullable = true
  default  = null
}

variable "email_simulator_only" {
  description = "Whether the app may only send email to Amazon's mailbox simulator, for deployments that hold real people's data but must not email them."
  type        = bool
  default     = false
}

variable "cluster" {
  description = "The ECS cluster that the services run on."
  type = object({
    id                     = string
    name                   = string
    capacity_provider_name = string
    vpc_id                 = string
    # Leave out when there is no load balancer, which also leaves out its alarms
    load_balancer = optional(object({
      arn_suffix = string
    }))
  })
}

variable "database" {
  type = object({
    name        = string
    user        = string
    endpoint    = string
    resource_id = string
    # Set when the role is created; later changes are ignored. -1 means no limit.
    connection_limit = optional(number, -1)
    # What the app's own role is granted on the database
    privileges      = optional(list(string), ["CONNECT", "TEMPORARY"])
    prevent_destroy = optional(bool, true)
  })
}

variable "assets" {
  description = "Where frontend assets are served from: an S3 bucket behind the given host name."
  type = object({
    bucket_name        = string
    host               = string
    cloudflare_zone_id = string
  })
}

variable "uploads" {
  type = object({
    bucket_name        = string
    domain_name        = string
    cloudflare_zone_id = string
  })
}

# Kept apart from anything that comes from the load balancer: its listener needs these certificates, and OpenTofu tracks
# dependencies per variable, so combining them would make a cycle
variable "certificates" {
  description = "Certificates for the load balancer to serve."
  type = object({
    # Zones in our Cloudflare account, which can be validated automatically. The first name is the certificate's main one.
    managed = optional(map(object({
      zone_id = string
      names   = list(string)
    })), {})
    external                               = optional(list(string), [])
    external_issued                        = optional(list(string), [])
    validation_records_published_elsewhere = optional(list(string), [])
  })
  default = {}
}

variable "github" {
  description = "The repository that deploys to this deployment."
  type = object({
    # Without its owner, which is what the GitHub provider takes
    repo_name         = string
    repo_full_name    = string
    oidc_provider_arn = string
    # Whether to set the repository's Actions variables. Only one deployment per repository can, since they share names.
    set_variables = bool
  })
}

variable "service" {
  description = "How the ECS services run."
  type = object({
    web_count          = number
    worker_count       = number
    autoscaling        = bool
    triggers           = optional(map(string), {})
    image              = optional(string, "ghcr.io/neinteractiveliterature/intercode:latest")
    extra_environment  = optional(map(string), {})
    omitted_parameters = optional(list(string), [])
    # SSM parameters that other modules manage, as a map of environment variable name to ARN. The app gets these and the
    # ones this module manages, less those omitted. Any other parameter under ssm_path doesn't reach it.
    extra_secret_arns = optional(map(string), {})
  })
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

variable "stripe" {
  type = object({
    publishable_key = string
    secret_key      = string
  })
  nullable = true
  default  = null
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

variable "ses_configuration_set" {
  type     = string
  nullable = true
  default  = null
}
