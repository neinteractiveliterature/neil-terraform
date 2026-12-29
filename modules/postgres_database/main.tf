# One app's database on a Postgres server that other apps share, and optionally the role the app connects as

terraform {
  required_providers {
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
  }
}

locals {
  role_name = coalesce(var.role_name, var.name)
  # A second login role, for rotating passwords without downtime. A role that signs in with IAM tokens has no use for it.
  has_alternate = var.manage_role && !var.iam_auth

  # Odd versions give the app role a, even ones role b, so each role's password is the newest version of its parity
  live_role = var.password_version % 2 == 1 ? "a" : "b"
  passwords = var.manage_role ? {
    (local.live_role)                    = module.password[0].current
    (local.live_role == "a" ? "b" : "a") = one(module.password[0].previous[*].secret)
  } : {}
}

# The newest password and, if there's a second role to hold it, the one before
module "password" {
  source = "../versioned_secret"
  count  = var.manage_role ? 1 : 0

  secret_versions     = local.has_alternate ? [var.password_version, var.password_version - 1] : [var.password_version]
  length              = 32
  previous_valid_days = null
}

resource "postgresql_role" "this" {
  count = var.manage_role ? 1 : 0

  name             = local.role_name
  login            = true
  password         = local.passwords["a"]
  connection_limit = var.connection_limit

  # Some roles predate Terraform management, so only their login and password are managed after creation
  lifecycle {
    prevent_destroy = var.prevent_destroy
    ignore_changes = [
      superuser,
      create_database,
      create_role,
      replication,
      bypass_row_level_security,
      inherit,
      connection_limit,
      search_path,
      valid_until,
      statement_timeout,
      roles,
      skip_reassign_owned,
      skip_drop_role,
    ]
  }
}

# Postgres roles have only one password each, so the app can't have its password changed without new connections
# failing until it's redeployed. Instead it moves between two interchangeable roles (see
# docs/rotating-database-passwords.md). This one owns nothing: it's a member of the role above and assumes it at login,
# so everything it creates is owned by that role.
resource "postgresql_role" "alternate" {
  count = local.has_alternate ? 1 : 0

  name        = "${local.role_name}_b"
  login       = true
  password    = local.passwords["b"]
  roles       = [postgresql_role.this[0].name]
  assume_role = postgresql_role.this[0].name
}

# A new database belongs to the app's role, so that it can restore into the public schema and run migrations. An existing
# one is left as it is, since changing most of these would destroy and recreate it.
resource "postgresql_database" "this" {
  name  = var.name
  owner = var.manage_role ? postgresql_role.this[0].name : null

  lifecycle {
    prevent_destroy = var.prevent_destroy
    ignore_changes = [
      owner,
      template,
      encoding,
      lc_collate,
      lc_ctype,
      tablespace_name,
      connection_limit,
      allow_connections,
      is_template,
    ]
  }
}

# These grants are authoritative, so privileges not listed here are removed. neiladmin is for admin work.
resource "postgresql_grant" "connect" {
  for_each = {
    (local.role_name) = var.privileges
    neiladmin         = ["CONNECT"]
  }

  database    = postgresql_database.this.name
  role        = each.key
  object_type = "database"
  privileges  = each.value

  depends_on = [postgresql_role.this]
}

# Postgres grants CONNECT on every database to PUBLIC by default, so without this any role on the server could connect
resource "postgresql_grant" "public_revoke" {
  database    = postgresql_database.this.name
  role        = "public"
  object_type = "database"
  privileges  = []

  # Grant each role its own CONNECT first so no app loses access mid-apply
  depends_on = [postgresql_grant.connect]
}

# Makes AWS require an IAM auth token for the role, and reject its password immediately
resource "postgresql_grant_role" "rds_iam" {
  count = var.iam_auth ? 1 : 0

  role       = postgresql_role.this[0].name
  grant_role = "rds_iam"
}
