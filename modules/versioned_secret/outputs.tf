output "current" {
  value     = random_password.this[tostring(var.secret_versions[0])].result
  sensitive = true
}

output "previous" {
  description = "Each older version, newest first, with when it expires (null if it doesn't)."
  value = [
    for index, version in var.secret_versions : {
      secret     = random_password.this[tostring(version)].result
      expires_at = one([for key, offset in time_offset.previous_expiry : offset.rfc3339 if key == tostring(var.secret_versions[index - 1])])
    } if index > 0
  ]
  sensitive = true
}
