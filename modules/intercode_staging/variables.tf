variable "intercode_ref" {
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

variable "subnet_ids" {
  type = list(string)
}

variable "alb_security_group_id" {
  type = string
}

variable "instance_security_group_id" {
  type = string
}

variable "instance_profile_arn" {
  type = string
}

variable "ami_id" {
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
