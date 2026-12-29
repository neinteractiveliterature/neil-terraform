variable "name" {
  description = "The database's name."
  type        = string
}

variable "role_name" {
  description = "The role the app connects as. Defaults to the database's name."
  type        = string
  default     = null
}

variable "manage_role" {
  description = "Whether to manage the role and its password. Turn off for a role that is looked after elsewhere."
  type        = bool
  default     = true
}

variable "password_version" {
  description = "Raise by one and apply to rotate the password the app connects with: see docs/rotating-database-passwords.md."
  type        = number
  default     = 1

  validation {
    condition     = var.password_version >= 1 && floor(var.password_version) == var.password_version
    error_message = "password_version must be a whole number, starting from 1."
  }

  validation {
    condition     = var.password_version == 1 || (var.manage_role && !var.iam_auth)
    error_message = "There is only a password to rotate when the module manages the role's password."
  }
}

variable "privileges" {
  description = "What the app's role is granted on the database."
  type        = list(string)
  default     = ["CONNECT", "TEMPORARY"]
}

variable "connection_limit" {
  description = "Set when the role is created; later changes are ignored. -1 means no limit."
  type        = number
  default     = -1
}

variable "iam_auth" {
  description = "Whether the role signs in with RDS IAM auth tokens instead of its password."
  type        = bool
  default     = false
}

variable "prevent_destroy" {
  description = "Whether to refuse to destroy the database and the role."
  type        = bool
  default     = true
}
