variable "secret_versions" {
  description = "The versions to keep, current one first. To rotate, put a new number in front, e.g. [2, 1]."
  type        = list(number)
}

variable "length" {
  description = "How long a newly generated secret is."
  type        = number
  default     = 48
}

variable "previous_valid_days" {
  description = "How long an older version is meant to be accepted after it's replaced, or null if it doesn't expire."
  type        = number
  default     = 7
}
