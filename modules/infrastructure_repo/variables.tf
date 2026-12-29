variable "name" {
  type        = string
  description = "The name of the infrastructure repo."
}

variable "plan_reviewer_username" {
  type        = string
  description = "The user who has permission to review plans."
}

variable "state_bucket_arn" {
  type        = string
  description = "The ARN of the S3 bucket that stores state."
}

variable "oidc_provider_arn" {
  type        = string
  description = "The ARN of the Github OIDC provider."
}

variable "db_instance_resource_id" {
  type        = string
  description = "The resource ID of the RDS instance that holds the production databases."
}
