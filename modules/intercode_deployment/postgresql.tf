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
        Resource = "arn:aws:rds-db:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:dbuser:${var.database.resource_id}/${module.database.role_name}"
      }
    ]
  })
}

module "database" {
  source = "../postgres_database"

  name             = var.database.name
  role_name        = var.database.user
  privileges       = var.database.privileges
  connection_limit = var.database.connection_limit
  prevent_destroy  = var.database.prevent_destroy
  iam_auth         = true
}

# Wraps the connection string in terraform_data so we can force it to wait
# on the rds_iam grant in the module via depends_on — database_url itself doesn't
# reference the grant's attributes, so without this, nothing would stop the
# new token-based URL from reaching SSM before the grant that makes tokens
# actually valid has landed.
resource "terraform_data" "intercode_production_database_url" {
  input = "postgres://${module.database.role_name}@${var.database.endpoint}/${module.database.name}?sslrootcert=rds-global-bundle.pem&aws_rds_iam_auth_token_generator=default"

  depends_on = [module.database]
}
