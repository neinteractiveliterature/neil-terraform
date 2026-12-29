# Lets the app's AWS identity (the IAM user and group that intercode_aws_resources creates) generate RDS IAM auth
# tokens for its database login
resource "aws_iam_group_policy" "intercode_production_rds_iam_auth" {
  name  = "rds-iam-auth"
  group = module.intercode_aws_resources.iam_group_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "RdsIamAuthConnect"
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:dbuser:${var.database.resource_id}/${postgresql_role.db_user.name}"
      }
    ]
  })
}

resource "random_password" "db_user" {
  length  = 32
  special = false
}

resource "postgresql_role" "db_user" {
  name     = var.database.user
  login    = true
  password = random_password.db_user.result

  connection_limit = var.database.connection_limit

  # This role predates Terraform management; only take over login/password
  # here and leave every other already-set attribute (connection_limit,
  # roles, superuser, etc.) exactly as it is so import can't reset something
  # unexpected on the live production role.
  lifecycle {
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

# A new database belongs to the app's role, so that it can restore into the public schema and run migrations. An existing
# one is left as it is, since changing most of these would destroy and recreate it.
resource "postgresql_database" "app" {
  name  = var.database.name
  owner = postgresql_role.db_user.name

  lifecycle {
    prevent_destroy = var.database.prevent_destroy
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
    (var.database.user) = var.database.privileges
    neiladmin           = ["CONNECT"]
  }

  database    = postgresql_database.app.name
  role        = each.key
  object_type = "database"
  privileges  = each.value

  depends_on = [postgresql_role.db_user]
}

# Postgres grants CONNECT on every database to PUBLIC by default, so without this any role on the server could connect
resource "postgresql_grant" "public_revoke" {
  database    = postgresql_database.app.name
  role        = "public"
  object_type = "database"
  privileges  = []

  # Grant each role its own CONNECT first so no app loses access mid-apply
  depends_on = [postgresql_grant.connect]
}

# Grants rds_iam to the database user, which makes AWS require an IAM
# auth token for this role and immediately rejects its password (confirmed
# via AWS docs — not gradual/coexisting, same as it was for neiladmin). Only
# safe now that the app (pg-aws_rds_iam, deployed) generates its own tokens
# instead of using a stored password for DATABASE_URL.
resource "postgresql_grant_role" "db_user_rds_iam" {
  role       = postgresql_role.db_user.name
  grant_role = "rds_iam"
}

# Wraps the connection string in terraform_data so we can force it to wait
# on the rds_iam grant above via depends_on — database_url itself doesn't
# reference the grant's attributes, so without this, nothing would stop the
# new token-based URL from reaching SSM before the grant that makes tokens
# actually valid has landed.
resource "terraform_data" "intercode_production_database_url" {
  input = "postgres://${postgresql_role.db_user.name}@${var.database.endpoint}/${var.database.name}?sslrootcert=rds-global-bundle.pem&aws_rds_iam_auth_token_generator=default"

  depends_on = [postgresql_grant_role.db_user_rds_iam]
}
