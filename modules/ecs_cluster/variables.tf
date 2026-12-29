variable "name" {
  type        = string
  description = "The name for this cluster."
}

variable "vpc_id" {
  type        = string
  description = "The ID of the VPC to put the cluster in."
}

variable "alarms_sns_topic_arn" {
  type        = string
  description = "The ARN of the SNS topic to send cluster alarms to."
}

variable "load_balancer_enabled" {
  type        = bool
  description = "Whether to have the load balancer, which bills by the hour, and its listeners."
  default     = true
}

variable "min_size" {
  type        = number
  description = "The fewest instances to run. 0 lets the cluster empty when no tasks are wanted."
  default     = 1
}

variable "ingress" {
  type = object({
    default = object({
      certificate_key  = string
      target_group_arn = string
    })
    certificates = map(string) # name => certificate ARN, including the default
    rules = map(object({
      priority         = number
      hostnames        = list(string)
      target_group_arn = string
    }))
  })
  default = null # no HTTPS listener
}
