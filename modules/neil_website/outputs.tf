# The value for the website's DATABASE_URL SST secret, in the format the app
# expects (the RDS CA bundle ships with the migrator in drizzle/).
output "database_url" {
  sensitive = true
  value     = "postgres://${module.database.role_name}:${module.database.password}@${var.database.endpoint}/${module.database.name}?sslrootcert=drizzle/rds-global-bundle.pem"
}

output "smtp_url" {
  sensitive = true
  value     = module.www_interactiveliterature_org_sst_github_deployment.smtp_url
}
