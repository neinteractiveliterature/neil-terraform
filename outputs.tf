# Outputs would go here, if we had any.

output "intercode_external_certificate_validation_records" {
  description = "CNAME records to add by hand so that the externally-hosted domains' certificates can be issued."
  value       = module.intercode_production.external_certificate_validation_records
}
