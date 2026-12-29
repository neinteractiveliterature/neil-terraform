module "cantrip_database" {
  source = "./modules/postgres_database"

  name = "cantrip_production"
  # CREATE is for new schemas and trusted extensions
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

# Password-authenticated connection string for the app. RDS forces SSL
# (rds.force_ssl), so clients should verify against the RDS CA bundle. Read it
# with `tofu output -raw cantrip_production_database_url`.
output "cantrip_production_database_url" {
  value     = "postgres://${module.cantrip_database.role_name}:${module.cantrip_database.password}@${module.shared_infrastructure.production_db_endpoint}/${module.cantrip_database.name}?sslmode=verify-full&sslrootcert=rds-global-bundle.pem"
  sensitive = true
}
