output "external_certificate_validation_records" {
  description = "CNAME records to add by hand so that the externally-hosted domains' certificates can be issued."
  value = {
    for name, certificate in aws_acm_certificate.intercode_external :
    name => one(certificate.domain_validation_options)
  }
}

output "lb_target_group_arn" {
  value = aws_lb_target_group.intercode.arn
}

output "alarm_sns_topic_arn" {
  value = module.intercode_aws_resources.alarm_sns_topic_arn
}

output "certificate_arns" {
  value = merge(
    { for key, validation in aws_acm_certificate_validation.intercode_managed : key => validation.certificate_arn },
    { for name in var.certificates.external_issued : name => aws_acm_certificate.intercode_external[name].arn },
  )
}

output "iam_group_name" {
  value = module.intercode_aws_resources.iam_group_name
}

# What redeploy_on_ssm_change needs to restart the tasks, which only read their parameters when they start
output "ssm_parameter_prefix" {
  value = "${var.ssm_path}/"
}

output "ecs_services" {
  value = {
    cluster  = var.cluster.name
    services = [for service in aws_ecs_service.intercode : service.name]
  }
}
