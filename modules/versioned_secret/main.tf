# A generated secret with numbered versions, so that it can be rotated while the previous value still works. It hands
# the values back to the caller, which decides where they go and what honors the old ones.

terraform {
  required_providers {
    random = {
      source = "hashicorp/random"
    }
    time = {
      source = "hashicorp/time"
    }
  }
}

resource "random_password" "this" {
  for_each = toset([for version in var.secret_versions : tostring(version)])

  length  = var.length
  special = false

  # An imported secret needn't match these, and must never be regenerated
  lifecycle {
    ignore_changes = [length, special]
  }
}

# When the version before each one stops being accepted
resource "time_offset" "previous_expiry" {
  for_each = var.previous_valid_days == null ? toset([]) : toset(keys(random_password.this))

  offset_days = var.previous_valid_days
}
