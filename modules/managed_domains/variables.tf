variable "neil_modules_ref" {
  description = "The ref to use for neil-terraform-modules."
  type        = string
  const       = true
}

variable "production_lb_dns_name" {
  description = "The public domain name of the production cluster's load balancer."
  type        = string
}

variable "cloudflare_account_id" {
  description = "The ID of the Cloudflare account that owns the domains."
  type        = string
}

variable "forwardemail_verification_records_by_domain" {
  type = map(string)
}

variable "security_headers_policy_id" {
  type = string
}

variable "aws_profile" {
  type = string
}
