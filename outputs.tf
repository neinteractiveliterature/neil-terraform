output "intercode_external_certificate_validation_records" {
  description = "CNAME records to add by hand so that the externally-hosted domains' certificates can be issued."
  value       = module.intercode_production.external_certificate_validation_records
}

output "cantrip_production_database_url" {
  value     = "postgres://${module.cantrip_database.role_name}:${module.cantrip_database.password}@${module.shared_infrastructure.production_db_endpoint}/${module.cantrip_database.name}?sslmode=verify-full&sslrootcert=rds-global-bundle.pem"
  sensitive = true
}
