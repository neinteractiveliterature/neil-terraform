variable "name" {
  type        = string
  description = "Prefix for the task families, services, log group, SSM path, S3 bucket, etc. e.g. listmonk-production."
}

variable "ssm_parameter_prefix" {
  type        = string
  description = "Prefix for SSM parameters.  Defaults to \"/[var.name]/\" if not set."
  nullable    = true
  default     = null
}

variable "s3_bucket_name" {
  type        = string
  description = "Name of the S3 bucket.  Defaults to var.name if not set."
  nullable    = true
  default     = null
}

variable "listmonk_image" {
  type        = string
  description = "Container image to use for Listmonk tasks."
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to run on."
}

variable "ecs_cluster_id" {
  type        = string
  description = "The ID of the ECS cluster to run on."
}

variable "ecs_capacity_provider_name" {
  type        = string
  description = "The name of the ECS capacity provider to use for Listmonk tasks."
}

variable "db_host" {
  type        = string
  description = "The hostname of the Postgres server."
}

variable "db_port" {
  type        = number
  description = "The Postgres port to connect to."
  default     = 5432
}

variable "db_name" {
  type        = string
  description = "The name of the Postgres database to use."
}

variable "db_user" {
  type        = string
  description = "The name of the Postgres role to use for accessing the database."
}

variable "iam_name_prefix" {
  description = "The prefix for the IAM role that starts the task (PREFIX-execution)."
  type        = string
}
