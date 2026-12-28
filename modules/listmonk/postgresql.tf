resource "random_password" "listmonk" {
  length = 20
}

resource "aws_ssm_parameter" "listmonk_db_password" {
  name  = "${coalesce(var.ssm_parameter_prefix, "/${var.name}/")}db_password"
  value = random_password.listmonk.result
  type  = "SecureString"
}

# Deliberately does NOT get rds_iam: this user has no AWS identity to mint
# IAM auth tokens with, and granting rds_iam would immediately invalidate the
# password below. Not a member of any other role and no createdb/createrole,
# so it can only touch what it owns.
resource "postgresql_role" "listmonk" {
  name     = var.db_user
  login    = true
  password = random_password.listmonk.result
}

resource "postgresql_database" "listmonk" {
  name  = var.db_name
  owner = postgresql_role.listmonk.name

  lifecycle {
    prevent_destroy = true
  }
}

# Postgres grants CONNECT on every database to PUBLIC by default; revoke it so
# only the owner (and neiladmin, for administration) can connect.
resource "postgresql_grant" "listmonk_public_revoke" {
  database    = postgresql_database.listmonk.name
  role        = "public"
  object_type = "database"
  privileges  = []

  depends_on = [postgresql_grant.listmonk_connect]
}

# The app's own role also gets CREATE (new schemas, and trusted extensions) and
# TEMPORARY (temporary tables). PUBLIC used to supply TEMPORARY and the role
# owns the database, so these are what it would have by default; they are
# listed because the grant is authoritative and removes anything not named.
# neiladmin only needs CONNECT.
resource "postgresql_grant" "listmonk_connect" {
  for_each = {
    (postgresql_role.listmonk.name) = ["CONNECT", "CREATE", "TEMPORARY"]
    neiladmin                       = ["CONNECT"]
  }

  database    = postgresql_database.listmonk.name
  role        = each.key
  object_type = "database"
  privileges  = each.value
}
