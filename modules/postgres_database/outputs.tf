output "name" {
  value = postgresql_database.this.name
}

output "role_name" {
  description = "The role the app should connect as, which alternates with password_version."
  value       = local.live_role == "b" ? postgresql_role.alternate[0].name : (var.manage_role ? postgresql_role.this[0].name : local.role_name)
}

output "password" {
  description = "The password of the role the app should connect as."
  value       = local.live_role == "b" ? postgresql_role.alternate[0].password : one(postgresql_role.this[*].password)
  sensitive   = true
}
