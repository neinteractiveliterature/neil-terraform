# The value for the website's DATABASE_URL SST secret, in the format the app
# expects (the RDS CA bundle ships with the migrator in drizzle/).
output "www_interactiveliterature_org_production_database_url" {
  sensitive = true
  value     = "postgres://${postgresql_role.www_interactiveliterature_org_production.name}:${random_password.www_interactiveliterature_org_production_db.result}@${var.database_endpoint}/${postgresql_database.app.name}?sslrootcert=drizzle/rds-global-bundle.pem"
}
