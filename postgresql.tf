provider "postgresql" {
  host                = module.shared_infrastructure.production_db_address
  port                = module.shared_infrastructure.production_db_port
  username            = "neiladmin"
  sslmode             = "require"
  superuser           = false
  aws_rds_iam_auth    = true
  aws_rds_iam_profile = var.aws_profile
  aws_rds_iam_region  = "us-east-1"
}

locals {
  # App databases on aws_db_instance.neil_production whose roles Terraform doesn't manage; the rest belong to their apps.
  # Each app connects as a role of the same name. The value says whether that role also needs CREATE on the database.
  production_databases = {
    arisia_furniture_production   = false
    glitchtip_production          = false
    intercon_feedback_production  = false
    intercon_furniture_production = false
    # Its role owns the database, so had CREATE before these grants took it away
    tapestries_furniture_production = true
  }
}

module "production_database" {
  source   = "./modules/postgres_database"
  for_each = local.production_databases

  name        = each.key
  manage_role = false
  privileges  = concat(["CONNECT", "TEMPORARY"], each.value ? ["CREATE"] : [])
}

# The server's own database isn't managed, but other roles still shouldn't connect to it
resource "postgresql_grant" "postgres_public_revoke" {
  database    = "postgres"
  role        = "public"
  object_type = "database"
  privileges  = []
}
