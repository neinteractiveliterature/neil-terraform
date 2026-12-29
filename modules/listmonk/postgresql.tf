module "database" {
  source = "../postgres_database"

  name      = var.db_name
  role_name = var.db_user
  # CREATE is for new schemas and trusted extensions, and TEMPORARY for refreshing materialized views
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

resource "aws_ssm_parameter" "listmonk_db_password" {
  name  = "${coalesce(var.ssm_parameter_prefix, "/${var.name}/")}db_password"
  value = module.database.password
  type  = "SecureString"
}
