variable "name" {
  description = "Prefix for the task families, services, log group and SSM path, e.g. intercode_production."
  type        = string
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

variable "target_group_arn" {
  type = string
}

variable "alarm_sns_topic_arn" {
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
