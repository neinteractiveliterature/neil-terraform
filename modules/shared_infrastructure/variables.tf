variable "ecs_cluster_alarms_sns_topic_arn" {
  type        = string
  description = "The ARN of the SNS topic to send ECS cluster alarms to."
}

variable "db_alarms_sns_topic_arn" {
  type        = string
  description = "The ARN of the SNS topic to send database alarms to."
}

variable "sms_alarm_topic_arns" {
  type        = list(string)
  description = "The ARNs of the SNS topics to send as SMS messages."
}

variable "twilio_account_sid" {
  type        = string
  description = "The SID of the Twilio account for sending SMS messages."
}

variable "production_ecs_cluster_ingress" {
  type        = any
  description = "Passed to modules/ecs_cluster; see its ingress variable for the shape."
  default     = null
}
