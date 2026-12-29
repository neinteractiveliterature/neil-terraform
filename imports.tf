moved {
  from = github_repository.neil_terraform
  to   = module.infrastructure_repo.github_repository.this
}

moved {
  from = aws_iam_role.ci_plan
  to   = module.infrastructure_repo.aws_iam_role.ci_plan
}

moved {
  from = aws_iam_role_policy.ci_plan
  to   = module.infrastructure_repo.aws_iam_role_policy.ci_plan
}

moved {
  from = aws_iam_role_policy_attachment.ci_plan
  to   = module.infrastructure_repo.aws_iam_role_policy_attachment.ci_plan
}

moved {
  from = aws_iam_role_policy_attachment.ci_plan_read_only
  to   = module.infrastructure_repo.aws_iam_role_policy_attachment.ci_plan_read_only
}

moved {
  from = github_repository_environment.plan
  to   = module.infrastructure_repo.github_repository_environment.plan
}

moved {
  from = github_repository_ruleset.main_history
  to   = module.infrastructure_repo.github_repository_ruleset.main_history
}

moved {
  from = github_repository_ruleset.main_review
  to   = module.infrastructure_repo.github_repository_ruleset.main_review
}

moved {
  from = github_workflow_repository_permissions.neil_terraform
  to   = module.infrastructure_repo.github_workflow_repository_permissions.this
}

# Shared infrastructure: VPC

moved {
  from = aws_vpc.main
  to   = module.shared_infrastructure.aws_vpc.main
}

moved {
  from = aws_internet_gateway.main
  to   = module.shared_infrastructure.aws_internet_gateway.main
}

moved {
  from = aws_route_table.internet_inbound
  to   = module.shared_infrastructure.aws_route_table.internet_inbound
}

# Shared infrastructure: database

moved {
  from = aws_db_parameter_group.production_pg17
  to   = module.shared_infrastructure.aws_db_parameter_group.production_pg17
}

moved {
  from = aws_iam_role.rds_enhanced_monitoring
  to   = module.shared_infrastructure.aws_iam_role.rds_enhanced_monitoring
}

moved {
  from = aws_iam_role_policy_attachment.rds_enhanced_monitoring
  to   = module.shared_infrastructure.aws_iam_role_policy_attachment.rds_enhanced_monitoring
}

moved {
  from = aws_iam_role_policy_attachments_exclusive.rds_enhanced_monitoring
  to   = module.shared_infrastructure.aws_iam_role_policy_attachments_exclusive.rds_enhanced_monitoring
}

moved {
  from = aws_db_instance.neil_production
  to   = module.shared_infrastructure.aws_db_instance.neil_production
}

moved {
  from = aws_rds_reserved_instance.neil_production_2026
  to   = module.shared_infrastructure.aws_rds_reserved_instance.neil_production_2026
}

moved {
  from = aws_cloudwatch_metric_alarm.neil_production_low_disk_space
  to   = module.shared_infrastructure.aws_cloudwatch_metric_alarm.neil_production_low_disk_space
}

moved {
  from = aws_cloudwatch_metric_alarm.neil_production_high_read_latency
  to   = module.shared_infrastructure.aws_cloudwatch_metric_alarm.neil_production_high_read_latency
}

# Shared infrastructure: alarm texts

moved {
  from = aws_ssm_parameter.alarm_sms_twilio_account_sid
  to   = module.shared_infrastructure.aws_ssm_parameter.alarm_sms_twilio_account_sid
}

moved {
  from = aws_ssm_parameter.alarm_sms_from
  to   = module.shared_infrastructure.aws_ssm_parameter.alarm_sms_from
}

moved {
  from = aws_cloudwatch_log_group.alarm_sms
  to   = module.shared_infrastructure.aws_cloudwatch_log_group.alarm_sms
}

moved {
  from = aws_iam_role.alarm_sms
  to   = module.shared_infrastructure.aws_iam_role.alarm_sms
}

moved {
  from = aws_iam_role_policy.alarm_sms
  to   = module.shared_infrastructure.aws_iam_role_policy.alarm_sms
}

moved {
  from = aws_lambda_function.alarm_sms
  to   = module.shared_infrastructure.aws_lambda_function.alarm_sms
}

moved {
  from = aws_lambda_permission.alarm_sms
  to   = module.shared_infrastructure.aws_lambda_permission.alarm_sms["arn:aws:sns:us-east-1:689053117832:intercode_production-alarms"]
}

moved {
  from = aws_sns_topic_subscription.alarm_sms
  to   = module.shared_infrastructure.aws_sns_topic_subscription.alarm_sms["arn:aws:sns:us-east-1:689053117832:intercode_production-alarms"]
}

# Shared infrastructure: Twilio

moved {
  from = twilio_phone_number.neil_010
  to   = module.shared_infrastructure.twilio_phone_number.neil_010
}

moved {
  from = twilio_phone_number.safety
  to   = module.shared_infrastructure.twilio_phone_number.safety
}

moved {
  from = twilio_messaging_service.charity
  to   = module.shared_infrastructure.twilio_messaging_service.charity
}

moved {
  from = twilio_messaging_phone_number.charity
  to   = module.shared_infrastructure.twilio_messaging_phone_number.charity
}

# Production ECS cluster and load balancer

moved {
  from = aws_security_group.alb
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_security_group.alb
}

moved {
  from = aws_vpc_security_group_ingress_rule.alb
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_vpc_security_group_ingress_rule.alb
}

moved {
  from = aws_vpc_security_group_egress_rule.alb
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_vpc_security_group_egress_rule.alb
}

moved {
  from = aws_security_group.ecs_instance
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_security_group.ecs_instance
}

moved {
  from = aws_vpc_security_group_ingress_rule.ecs_instance_from_alb
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_vpc_security_group_ingress_rule.ecs_instance_from_alb
}

moved {
  from = aws_vpc_security_group_egress_rule.ecs_instance
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_vpc_security_group_egress_rule.ecs_instance
}

moved {
  from = aws_iam_role.ecs_instance
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_iam_role.ecs_instance
}

moved {
  from = aws_iam_role_policy_attachment.ecs_instance
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_iam_role_policy_attachment.ecs_instance
}

moved {
  from = aws_iam_instance_profile.ecs_instance
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_iam_instance_profile.ecs_instance
}

moved {
  from = aws_launch_template.ecs
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_launch_template.ecs
}

moved {
  from = aws_autoscaling_group.ecs
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_autoscaling_group.ecs
}

moved {
  from = aws_ecs_capacity_provider.ec2
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_ecs_capacity_provider.ec2
}

moved {
  from = aws_lb_listener.http
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener.http[0]
}

moved {
  from = aws_ecs_cluster.neil_production
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_ecs_cluster.this
}

moved {
  from = aws_ecs_cluster_capacity_providers.neil_production
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_ecs_cluster_capacity_providers.this
}

moved {
  from = aws_lb.neil_production
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb.this[0]
}

moved {
  from = aws_cloudwatch_metric_alarm.neil_production_ecs_surplus_cpu_charges
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_cloudwatch_metric_alarm.ecs_surplus_cpu_charges
}

# Intercode production: modules

moved {
  from = module.intercode_ecs_production
  to   = module.intercode_production
}

moved {
  from = module.intercode_aws_resources
  to   = module.intercode_production.module.intercode_aws_resources
}

moved {
  from = module.intercode_assets_bucket
  to   = module.intercode_production.module.intercode_assets_bucket
}

moved {
  from = module.assets_neilhosting_net_cloudfront
  to   = module.intercode_production.module.intercode_assets_cloudfront
}

# Intercode production: resources

moved {
  from = aws_lb_target_group.intercode
  to   = module.intercode_production.aws_lb_target_group.intercode
}

moved {
  from = aws_cloudwatch_metric_alarm.intercode_alb
  to   = module.intercode_production.aws_cloudwatch_metric_alarm.intercode_alb
}

moved {
  from = aws_cloudwatch_metric_alarm.intercode_slow_responses
  to   = module.intercode_production.aws_cloudwatch_metric_alarm.intercode_slow_responses[0]
}

moved {
  from = aws_acm_certificate.intercode_managed
  to   = module.intercode_production.aws_acm_certificate.intercode_managed
}

moved {
  from = cloudflare_dns_record.intercode_certificate_validation
  to   = module.intercode_production.cloudflare_dns_record.intercode_certificate_validation
}

moved {
  from = aws_acm_certificate_validation.intercode_managed
  to   = module.intercode_production.aws_acm_certificate_validation.intercode_managed
}

moved {
  from = aws_acm_certificate.intercode_external
  to   = module.intercode_production.aws_acm_certificate.intercode_external
}

moved {
  from = aws_iam_role.intercode_ecs_deploy
  to   = module.intercode_production.aws_iam_role.intercode_ecs_deploy
}

moved {
  from = aws_iam_role_policy.intercode_ecs_deploy
  to   = module.intercode_production.aws_iam_role_policy.intercode_ecs_deploy
}

moved {
  from = github_actions_variable.intercode_ecs_deploy_role_arn
  to   = module.intercode_production.github_actions_variable.intercode_ecs_deploy_role_arn[0]
}

moved {
  from = github_actions_variable.intercode_ecs_run_release_task
  to   = module.intercode_production.github_actions_variable.intercode_ecs_run_release_task[0]
}

moved {
  from = github_actions_variable.intercode_assets_bucket
  to   = module.intercode_production.github_actions_variable.intercode_assets_bucket[0]
}

moved {
  from = github_actions_variable.intercode_assets_upload_role_arn
  to   = module.intercode_production.github_actions_variable.intercode_assets_upload_role_arn[0]
}

moved {
  from = github_actions_variable.intercode_assets_host
  to   = module.intercode_production.github_actions_variable.intercode_assets_host[0]
}

moved {
  from = aws_cloudfront_response_headers_policy.intercode_assets_cors
  to   = module.intercode_production.aws_cloudfront_response_headers_policy.intercode_assets_cors
}

moved {
  from = cloudflare_turnstile_widget.intercode
  to   = module.intercode_production.cloudflare_turnstile_widget.intercode
}

moved {
  from = stripe_webhook_endpoint.intercode_connect
  to   = module.intercode_production.stripe_webhook_endpoint.intercode_connect[0]
}

moved {
  from = aws_iam_group_policy.intercode_production_rds_iam_auth
  to   = module.intercode_production.aws_iam_group_policy.intercode_production_rds_iam_auth
}

moved {
  from = terraform_data.intercode_production_database_url
  to   = module.intercode_production.terraform_data.intercode_production_database_url
}

moved {
  from = cloudflare_dns_record.assets_neilhosting_net
  to   = module.intercode_production.cloudflare_dns_record.assets
}

moved {
  from = random_password.intercode_production_db
  to   = module.intercode_production.random_password.db_user
}

moved {
  from = postgresql_role.intercode_production
  to   = module.intercode_production.postgresql_role.db_user
}

moved {
  from = postgresql_grant_role.intercode_production_rds_iam
  to   = module.intercode_production.postgresql_grant_role.db_user_rds_iam
}

moved {
  from = aws_cloudwatch_event_rule.intercode_production_ssm_manual_edit
  to   = module.intercode_production.aws_cloudwatch_event_rule.ssm_manual_edit
}

moved {
  from = aws_cloudwatch_event_target.intercode_production_ssm_manual_edit
  to   = module.intercode_production.aws_cloudwatch_event_target.ssm_manual_edit
}

moved {
  from = aws_sns_topic.intercode_production_ssm_manual_edit
  to   = module.intercode_production.aws_sns_topic.ssm_manual_edit
}

moved {
  from = aws_sns_topic_policy.intercode_production_ssm_manual_edit
  to   = module.intercode_production.aws_sns_topic_policy.ssm_manual_edit
}

moved {
  from = aws_sns_topic_subscription.intercode_production_ssm_manual_edit
  to   = module.intercode_production.aws_sns_topic_subscription.ssm_manual_edit
}

# HTTPS listener, now owned by the cluster

moved {
  from = aws_lb_listener.https
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener.https[0]
}

moved {
  from = aws_lb_listener_certificate.intercode["*.beconlarp.com"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["*.beconlarp.com"]
}

moved {
  from = aws_lb_listener_certificate.intercode["*.festivalofthelarps.com"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["*.festivalofthelarps.com"]
}

moved {
  from = aws_lb_listener_certificate.intercode["*.tapestrieslarp.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["*.tapestrieslarp.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["5pi-con.natbudin.com"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["5pi-con.natbudin.com"]
}

moved {
  from = aws_lb_listener_certificate.intercode["concentral.net"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["concentral.net"]
}

moved {
  from = aws_lb_listener_certificate.intercode["extraconlarp.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["extraconlarp.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["interactiveliterature.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["interactiveliterature.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["interconlarp.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["interconlarp.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["occultopus.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["occultopus.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["signups.greaterbostonlarpsociety.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["signups.greaterbostonlarpsociety.org"]
}

moved {
  from = aws_lb_listener_certificate.intercode["thepitch.aegames.org"]
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_certificate.this["thepitch.aegames.org"]
}

moved {
  from = module.listmonk_production.aws_lb_listener_rule.listmonk
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_lb_listener_rule.this["listmonk"]
}

# Intercode's CPU credit alarm, now owned by the cluster

moved {
  from = aws_cloudwatch_metric_alarm.ecs_cpu_surplus_charged
  to   = module.shared_infrastructure.module.production_ecs_cluster.aws_cloudwatch_metric_alarm.ecs_cpu_credits_billed
}

# Staging ECS cluster

moved {
  from = module.intercode_staging[0].aws_ecs_cluster.staging
  to   = module.intercode_staging[0].module.staging_ecs_cluster.aws_ecs_cluster.this
}

moved {
  from = module.intercode_staging[0].aws_launch_template.staging
  to   = module.intercode_staging[0].module.staging_ecs_cluster.aws_launch_template.ecs
}

moved {
  from = module.intercode_staging[0].aws_autoscaling_group.staging
  to   = module.intercode_staging[0].module.staging_ecs_cluster.aws_autoscaling_group.ecs
}

moved {
  from = module.intercode_staging[0].aws_ecs_capacity_provider.staging
  to   = module.intercode_staging[0].module.staging_ecs_cluster.aws_ecs_capacity_provider.ec2
}

moved {
  from = module.intercode_staging[0].aws_ecs_cluster_capacity_providers.staging
  to   = module.intercode_staging[0].module.staging_ecs_cluster.aws_ecs_cluster_capacity_providers.this
}

# Staging services and target group

moved {
  from = module.intercode_staging[0].module.ecs
  to   = module.intercode_staging[0].module.deployment
}

moved {
  from = module.intercode_staging[0].aws_lb_target_group.staging
  to   = module.intercode_staging[0].module.deployment.aws_lb_target_group.intercode
}

# Uploads distribution, now part of the deployment module
moved {
  from = cloudflare_dns_record.uploads_neilhosting_net
  to   = module.intercode_production.cloudflare_dns_record.uploads_neilhosting_net
}

moved {
  from = module.uploads_neilhosting_net_cloudfront
  to   = module.intercode_production.module.uploads_neilhosting_net_cloudfront
}

# Staging's AWS resources, now created by the deployment module
moved {
  from = module.intercode_staging[0].module.aws_resources
  to   = module.intercode_staging[0].module.deployment.module.intercode_aws_resources
}

# Staging's database login, now created by the deployment module

moved {
  from = module.intercode_staging[0].random_password.db
  to   = module.intercode_staging[0].module.deployment.random_password.db_user
}

moved {
  from = module.intercode_staging[0].postgresql_role.staging
  to   = module.intercode_staging[0].module.deployment.postgresql_role.db_user
}

moved {
  from = module.intercode_staging[0].postgresql_grant_role.staging_rds_iam
  to   = module.intercode_staging[0].module.deployment.postgresql_grant_role.db_user_rds_iam
}

moved {
  from = module.intercode_staging[0].terraform_data.database_url
  to   = module.intercode_staging[0].module.deployment.terraform_data.intercode_production_database_url
}

moved {
  from = module.intercode_staging[0].aws_iam_group_policy.rds_iam_auth
  to   = module.intercode_staging[0].module.deployment.aws_iam_group_policy.intercode_production_rds_iam_auth
}

# Staging's certificate, now issued by the deployment module

moved {
  from = module.intercode_staging[0].aws_acm_certificate.staging
  to   = module.intercode_staging[0].module.deployment.aws_acm_certificate.intercode_managed["staging.neilhosting.net"]
}

moved {
  from = module.intercode_staging[0].aws_acm_certificate_validation.staging
  to   = module.intercode_staging[0].module.deployment.aws_acm_certificate_validation.intercode_managed["staging.neilhosting.net"]
}

moved {
  from = module.intercode_staging[0].cloudflare_dns_record.staging_certificate_validation
  to   = module.intercode_staging[0].module.deployment.cloudflare_dns_record.intercode_certificate_validation["*.staging.neilhosting.net"]
}

moved {
  from = postgresql_database.production["intercode_production"]
  to   = module.intercode_production.postgresql_database.app
}

moved {
  from = postgresql_grant.production_connect["intercode_production/self"]
  to   = module.intercode_production.postgresql_grant.connect["intercode_production"]
}

moved {
  from = postgresql_grant.production_connect["intercode_production/neiladmin"]
  to   = module.intercode_production.postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["intercode_production"]
  to   = module.intercode_production.postgresql_grant.public_revoke
}

moved {
  from = module.intercode_staging[0].postgresql_database.staging
  to   = module.intercode_staging[0].module.deployment.postgresql_database.app
}

moved {
  from = module.intercode_staging[0].postgresql_grant.connect["intercode_staging"]
  to   = module.intercode_staging[0].module.deployment.postgresql_grant.connect["intercode_staging"]
}

moved {
  from = module.intercode_staging[0].postgresql_grant.connect["neiladmin"]
  to   = module.intercode_staging[0].module.deployment.postgresql_grant.connect["neiladmin"]
}

moved {
  from = module.intercode_staging[0].postgresql_grant.public_revoke
  to   = module.intercode_staging[0].module.deployment.postgresql_grant.public_revoke
}

moved {
  from = module.intercode_production.cloudflare_turnstile_widget.intercode
  to   = module.intercode_production.cloudflare_turnstile_widget.intercode[0]
}

moved {
  from = sentry_project.intercode
  to   = module.intercode_production.sentry_project.intercode
}

moved {
  from = module.intercode_sentry
  to   = module.intercode_production.module.sentry
}

moved {
  from = module.intercode_staging[0].sentry_project.staging
  to   = module.intercode_staging[0].module.deployment.sentry_project.intercode
}

moved {
  from = module.intercode_staging[0].module.sentry
  to   = module.intercode_staging[0].module.deployment.module.sentry
}

moved {
  from = module.intercode_staging[0].aws_s3_bucket_ownership_controls.uploads
  to   = module.intercode_staging[0].module.deployment.module.intercode_aws_resources.aws_s3_bucket_ownership_controls.uploads
}

# The policy is renamed, so it is replaced
moved {
  from = module.intercode_staging[0].aws_iam_group_policy.guardrails
  to   = module.intercode_staging[0].module.deployment.aws_iam_group_policy.email_simulator_only[0]
}

moved {
  from = module.intercode_staging[0].module.deployment
  to   = module.intercode_staging_deployment[0]
}

moved {
  from = module.intercode_staging[0].module.staging_ecs_cluster
  to   = module.staging_ecs_cluster[0]
}

moved {
  from = module.intercode_staging[0].cloudflare_dns_record.staging
  to   = cloudflare_dns_record.staging
}

moved {
  from = postgresql_database.production["www_interactiveliterature_org_production"]
  to   = module.neil_website_production.postgresql_database.app
}

moved {
  from = postgresql_grant.production_connect["www_interactiveliterature_org_production/self"]
  to   = module.neil_website_production.postgresql_grant.connect["www_interactiveliterature_org_production"]
}

moved {
  from = postgresql_grant.production_connect["www_interactiveliterature_org_production/neiladmin"]
  to   = module.neil_website_production.postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["www_interactiveliterature_org_production"]
  to   = module.neil_website_production.postgresql_grant.public_revoke
}

moved {
  from = postgresql_role.www_interactiveliterature_org_production
  to   = module.neil_website_production.postgresql_role.www_interactiveliterature_org_production
}

moved {
  from = random_password.www_interactiveliterature_org_production_db
  to   = module.neil_website_production.random_password.www_interactiveliterature_org_production_db
}

moved {
  from = module.intercode_production.random_password.db_user
  to   = module.intercode_production.module.database.module.password[0].random_password.this["1"]
}

moved {
  from = module.intercode_production.postgresql_role.db_user
  to   = module.intercode_production.module.database.postgresql_role.this[0]
}

moved {
  from = module.intercode_production.postgresql_database.app
  to   = module.intercode_production.module.database.postgresql_database.this
}

moved {
  from = module.intercode_production.postgresql_grant.connect["intercode_production"]
  to   = module.intercode_production.module.database.postgresql_grant.connect["intercode_production"]
}

moved {
  from = module.intercode_production.postgresql_grant.connect["neiladmin"]
  to   = module.intercode_production.module.database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = module.intercode_production.postgresql_grant.public_revoke
  to   = module.intercode_production.module.database.postgresql_grant.public_revoke
}

moved {
  from = module.intercode_production.postgresql_grant_role.db_user_rds_iam
  to   = module.intercode_production.module.database.postgresql_grant_role.rds_iam[0]
}

moved {
  from = module.intercode_staging_deployment[0].random_password.db_user
  to   = module.intercode_staging_deployment[0].module.database.module.password[0].random_password.this["1"]
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_role.db_user
  to   = module.intercode_staging_deployment[0].module.database.postgresql_role.this[0]
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_database.app
  to   = module.intercode_staging_deployment[0].module.database.postgresql_database.this
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_grant.connect["intercode_staging"]
  to   = module.intercode_staging_deployment[0].module.database.postgresql_grant.connect["intercode_staging"]
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_grant.connect["neiladmin"]
  to   = module.intercode_staging_deployment[0].module.database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_grant.public_revoke
  to   = module.intercode_staging_deployment[0].module.database.postgresql_grant.public_revoke
}

moved {
  from = module.intercode_staging_deployment[0].postgresql_grant_role.db_user_rds_iam
  to   = module.intercode_staging_deployment[0].module.database.postgresql_grant_role.rds_iam[0]
}

moved {
  from = module.listmonk_production.random_password.listmonk
  to   = module.listmonk_production.module.database.module.password[0].random_password.this["1"]
}

moved {
  from = module.listmonk_production.postgresql_role.listmonk
  to   = module.listmonk_production.module.database.postgresql_role.this[0]
}

moved {
  from = module.listmonk_production.postgresql_database.listmonk
  to   = module.listmonk_production.module.database.postgresql_database.this
}

moved {
  from = module.listmonk_production.postgresql_grant.listmonk_connect["listmonk_production"]
  to   = module.listmonk_production.module.database.postgresql_grant.connect["listmonk_production"]
}

moved {
  from = module.listmonk_production.postgresql_grant.listmonk_connect["neiladmin"]
  to   = module.listmonk_production.module.database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = module.listmonk_production.postgresql_grant.listmonk_public_revoke
  to   = module.listmonk_production.module.database.postgresql_grant.public_revoke
}

moved {
  from = module.neil_website_production.random_password.www_interactiveliterature_org_production_db
  to   = module.neil_website_production.module.database.module.password[0].random_password.this["1"]
}

moved {
  from = module.neil_website_production.postgresql_role.www_interactiveliterature_org_production
  to   = module.neil_website_production.module.database.postgresql_role.this[0]
}

moved {
  from = module.neil_website_production.postgresql_database.app
  to   = module.neil_website_production.module.database.postgresql_database.this
}

moved {
  from = module.neil_website_production.postgresql_grant.connect["www_interactiveliterature_org_production"]
  to   = module.neil_website_production.module.database.postgresql_grant.connect["www_interactiveliterature_org_production"]
}

moved {
  from = module.neil_website_production.postgresql_grant.connect["neiladmin"]
  to   = module.neil_website_production.module.database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = module.neil_website_production.postgresql_grant.public_revoke
  to   = module.neil_website_production.module.database.postgresql_grant.public_revoke
}

moved {
  from = random_password.cantrip_production_db
  to   = module.cantrip_database.module.password[0].random_password.this["1"]
}

moved {
  from = postgresql_role.cantrip_production
  to   = module.cantrip_database.postgresql_role.this[0]
}

moved {
  from = postgresql_database.cantrip_production
  to   = module.cantrip_database.postgresql_database.this
}

moved {
  from = postgresql_grant.cantrip_production_connect["cantrip_production"]
  to   = module.cantrip_database.postgresql_grant.connect["cantrip_production"]
}

moved {
  from = postgresql_grant.cantrip_production_connect["neiladmin"]
  to   = module.cantrip_database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.cantrip_production_public_revoke
  to   = module.cantrip_database.postgresql_grant.public_revoke
}

moved {
  from = random_password.rotator_production_db
  to   = module.rotator_database.module.password[0].random_password.this["1"]
}

moved {
  from = postgresql_role.rotator_production
  to   = module.rotator_database.postgresql_role.this[0]
}

moved {
  from = postgresql_database.production["rotator_production"]
  to   = module.rotator_database.postgresql_database.this
}

moved {
  from = postgresql_grant.production_public_revoke["rotator_production"]
  to   = module.rotator_database.postgresql_grant.public_revoke
}

moved {
  from = postgresql_grant.production_connect["rotator_production/self"]
  to   = module.rotator_database.postgresql_grant.connect["rotator_production"]
}

moved {
  from = postgresql_grant.production_connect["rotator_production/neiladmin"]
  to   = module.rotator_database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = random_password.larp_library_production_db
  to   = module.larp_library_database.module.password[0].random_password.this["1"]
}

moved {
  from = postgresql_role.larp_library_production
  to   = module.larp_library_database.postgresql_role.this[0]
}

moved {
  from = postgresql_database.production["larp_library_production"]
  to   = module.larp_library_database.postgresql_database.this
}

moved {
  from = postgresql_grant.production_public_revoke["larp_library_production"]
  to   = module.larp_library_database.postgresql_grant.public_revoke
}

moved {
  from = postgresql_grant.production_connect["larp_library_production/self"]
  to   = module.larp_library_database.postgresql_grant.connect["larp_library_production"]
}

moved {
  from = postgresql_grant.production_connect["larp_library_production/neiladmin"]
  to   = module.larp_library_database.postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_database.production["arisia_furniture_production"]
  to   = module.production_database["arisia_furniture_production"].postgresql_database.this
}

moved {
  from = postgresql_grant.production_connect["arisia_furniture_production/self"]
  to   = module.production_database["arisia_furniture_production"].postgresql_grant.connect["arisia_furniture_production"]
}

moved {
  from = postgresql_grant.production_connect["arisia_furniture_production/neiladmin"]
  to   = module.production_database["arisia_furniture_production"].postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["arisia_furniture_production"]
  to   = module.production_database["arisia_furniture_production"].postgresql_grant.public_revoke
}

moved {
  from = postgresql_database.production["glitchtip_production"]
  to   = module.production_database["glitchtip_production"].postgresql_database.this
}

moved {
  from = postgresql_grant.production_connect["glitchtip_production/self"]
  to   = module.production_database["glitchtip_production"].postgresql_grant.connect["glitchtip_production"]
}

moved {
  from = postgresql_grant.production_connect["glitchtip_production/neiladmin"]
  to   = module.production_database["glitchtip_production"].postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["glitchtip_production"]
  to   = module.production_database["glitchtip_production"].postgresql_grant.public_revoke
}

moved {
  from = postgresql_database.production["intercon_feedback_production"]
  to   = module.production_database["intercon_feedback_production"].postgresql_database.this
}

moved {
  from = postgresql_grant.production_connect["intercon_feedback_production/self"]
  to   = module.production_database["intercon_feedback_production"].postgresql_grant.connect["intercon_feedback_production"]
}

moved {
  from = postgresql_grant.production_connect["intercon_feedback_production/neiladmin"]
  to   = module.production_database["intercon_feedback_production"].postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["intercon_feedback_production"]
  to   = module.production_database["intercon_feedback_production"].postgresql_grant.public_revoke
}

moved {
  from = postgresql_database.production["intercon_furniture_production"]
  to   = module.production_database["intercon_furniture_production"].postgresql_database.this
}

moved {
  from = postgresql_grant.production_connect["intercon_furniture_production/self"]
  to   = module.production_database["intercon_furniture_production"].postgresql_grant.connect["intercon_furniture_production"]
}

moved {
  from = postgresql_grant.production_connect["intercon_furniture_production/neiladmin"]
  to   = module.production_database["intercon_furniture_production"].postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["intercon_furniture_production"]
  to   = module.production_database["intercon_furniture_production"].postgresql_grant.public_revoke
}

moved {
  from = postgresql_database.production["tapestries_furniture_production"]
  to   = module.production_database["tapestries_furniture_production"].postgresql_database.this
}

moved {
  from = postgresql_grant.production_connect["tapestries_furniture_production/self"]
  to   = module.production_database["tapestries_furniture_production"].postgresql_grant.connect["tapestries_furniture_production"]
}

moved {
  from = postgresql_grant.production_connect["tapestries_furniture_production/neiladmin"]
  to   = module.production_database["tapestries_furniture_production"].postgresql_grant.connect["neiladmin"]
}

moved {
  from = postgresql_grant.production_public_revoke["tapestries_furniture_production"]
  to   = module.production_database["tapestries_furniture_production"].postgresql_grant.public_revoke
}

moved {
  from = postgresql_grant.production_public_revoke["postgres"]
  to   = postgresql_grant.postgres_public_revoke
}

moved {
  from = random_password.rotator_better_auth
  to   = module.rotator_better_auth_secret.random_password.this
}

moved {
  from = time_offset.rotator_better_auth_previous_expiry
  to   = module.rotator_better_auth_secret.time_offset.previous_expiry
}

moved {
  from = random_password.larp_library_better_auth
  to   = module.larp_library_better_auth_secret.random_password.this
}

moved {
  from = time_offset.larp_library_better_auth_previous_expiry
  to   = module.larp_library_better_auth_secret.time_offset.previous_expiry
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_intercode_cname
  to   = cloudflare_dns_record.intercode_docs_site_cname
}

moved {
  from = aws_s3_bucket.interactiveliterature_org_wordpress_backups
  to   = module.managed_domains.aws_s3_bucket.interactiveliterature_org_wordpress_backups
}

moved {
  from = aws_s3_bucket.interconlarp_org
  to   = module.managed_domains.aws_s3_bucket.interconlarp_org
}

moved {
  from = aws_s3_bucket.www_interactiveliterature_org
  to   = module.managed_domains.aws_s3_bucket.www_interactiveliterature_org
}

moved {
  from = aws_s3_bucket_acl.interconlarp_org
  to   = module.managed_domains.aws_s3_bucket_acl.interconlarp_org
}

moved {
  from = aws_s3_bucket_acl.www_interactiveliterature_org
  to   = module.managed_domains.aws_s3_bucket_acl.www_interactiveliterature_org
}

moved {
  from = aws_s3_bucket_website_configuration.interconlarp_org
  to   = module.managed_domains.aws_s3_bucket_website_configuration.interconlarp_org
}

moved {
  from = aws_s3_bucket_website_configuration.www_interactiveliterature_org
  to   = module.managed_domains.aws_s3_bucket_website_configuration.www_interactiveliterature_org
}

moved {
  from = cloudflare_dns_record.concentral_net_cname
  to   = module.managed_domains.cloudflare_dns_record.concentral_net_cname
}

moved {
  from = cloudflare_dns_record.concentral_net_convention_subdomain_aws
  to   = module.managed_domains.cloudflare_dns_record.concentral_net_convention_subdomain_aws
}

moved {
  from = cloudflare_dns_record.extraconlarp_org_convention_subdomain_aws
  to   = module.managed_domains.cloudflare_dns_record.extraconlarp_org_convention_subdomain_aws
}

moved {
  from = cloudflare_dns_record.extraconlarp_org_google_site_verification_record
  to   = module.managed_domains.cloudflare_dns_record.extraconlarp_org_google_site_verification_record
}

moved {
  from = cloudflare_dns_record.extraconlarp_org_spf_record
  to   = module.managed_domains.cloudflare_dns_record.extraconlarp_org_spf_record
}

moved {
  from = cloudflare_dns_record.extraconlarp_org_wildcard_cname
  to   = module.managed_domains.cloudflare_dns_record.extraconlarp_org_wildcard_cname
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_convention_subdomain_aws
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_convention_subdomain_aws
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_google_site_verification_record
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_google_site_verification_record
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_listmonk_cname
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_listmonk_cname
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_litform_cname
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_litform_cname
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_old_cname
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_old_cname
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_spf_record
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_spf_record
}

moved {
  from = cloudflare_dns_record.interactiveliterature_org_wildcard_cname
  to   = module.managed_domains.cloudflare_dns_record.interactiveliterature_org_wildcard_cname
}

moved {
  from = cloudflare_dns_record.interconlarp_org_apex_alias
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_apex_alias
}

moved {
  from = cloudflare_dns_record.interconlarp_org_convention_subdomain_aws
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_convention_subdomain_aws
}

moved {
  from = cloudflare_dns_record.interconlarp_org_furniture_cname
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_furniture_cname
}

moved {
  from = cloudflare_dns_record.interconlarp_org_google_site_verification_record
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_google_site_verification_record
}

moved {
  from = cloudflare_dns_record.interconlarp_org_spf_record
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_spf_record
}

moved {
  from = cloudflare_dns_record.interconlarp_org_wildcard_cname
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_wildcard_cname
}

moved {
  from = cloudflare_dns_record.interconlarp_org_www_cname
  to   = module.managed_domains.cloudflare_dns_record.interconlarp_org_www_cname
}

moved {
  from = cloudflare_dns_record.larplibrary_org_spf
  to   = module.managed_domains.cloudflare_dns_record.larplibrary_org_spf
}

moved {
  from = cloudflare_dns_record.neilhosting_net_hosted_orgs
  to   = module.managed_domains.cloudflare_dns_record.neilhosting_net_hosted_orgs
}

moved {
  from = cloudflare_dns_record.neilhosting_net_intercode_subdomain_aws
  to   = module.managed_domains.cloudflare_dns_record.neilhosting_net_intercode_subdomain_aws
}

moved {
  from = cloudflare_dns_record.neilhosting_net_spf
  to   = module.managed_domains.cloudflare_dns_record.neilhosting_net_spf
}

moved {
  from = cloudflare_dns_record.neilhosting_net_wildcard_cname
  to   = module.managed_domains.cloudflare_dns_record.neilhosting_net_wildcard_cname
}

moved {
  from = cloudflare_dns_record.occultopus_org_cname
  to   = module.managed_domains.cloudflare_dns_record.occultopus_org_cname
}

moved {
  from = cloudflare_ruleset.concentral_net_config
  to   = module.managed_domains.cloudflare_ruleset.concentral_net_config
}

moved {
  from = cloudflare_ruleset.extraconlarp_org_config
  to   = module.managed_domains.cloudflare_ruleset.extraconlarp_org_config
}

moved {
  from = cloudflare_ruleset.interactiveliterature_org_config
  to   = module.managed_domains.cloudflare_ruleset.interactiveliterature_org_config
}

moved {
  from = cloudflare_ruleset.interconlarp_org_config
  to   = module.managed_domains.cloudflare_ruleset.interconlarp_org_config
}

moved {
  from = cloudflare_ruleset.neilhosting_net_config
  to   = module.managed_domains.cloudflare_ruleset.neilhosting_net_config
}

moved {
  from = cloudflare_zone.concentral_net
  to   = module.managed_domains.cloudflare_zone.concentral_net
}

moved {
  from = cloudflare_zone.extraconlarp_org
  to   = module.managed_domains.cloudflare_zone.extraconlarp_org
}

moved {
  from = cloudflare_zone.interactiveliterature_org
  to   = module.managed_domains.cloudflare_zone.interactiveliterature_org
}

moved {
  from = cloudflare_zone.interconlarp_org
  to   = module.managed_domains.cloudflare_zone.interconlarp_org
}

moved {
  from = cloudflare_zone.larplibrary_org
  to   = module.managed_domains.cloudflare_zone.larplibrary_org
}

moved {
  from = cloudflare_zone.neilhosting_net
  to   = module.managed_domains.cloudflare_zone.neilhosting_net
}

moved {
  from = cloudflare_zone.occultopus_org
  to   = module.managed_domains.cloudflare_zone.occultopus_org
}

moved {
  from = cloudflare_zone_setting.concentral_net_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.concentral_net_always_use_https
}

moved {
  from = cloudflare_zone_setting.concentral_net_security_header
  to   = module.managed_domains.cloudflare_zone_setting.concentral_net_security_header
}

moved {
  from = cloudflare_zone_setting.concentral_net_ssl
  to   = module.managed_domains.cloudflare_zone_setting.concentral_net_ssl
}

moved {
  from = cloudflare_zone_setting.extraconlarp_org_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.extraconlarp_org_always_use_https
}

moved {
  from = cloudflare_zone_setting.extraconlarp_org_min_tls_version
  to   = module.managed_domains.cloudflare_zone_setting.extraconlarp_org_min_tls_version
}

moved {
  from = cloudflare_zone_setting.extraconlarp_org_security_header
  to   = module.managed_domains.cloudflare_zone_setting.extraconlarp_org_security_header
}

moved {
  from = cloudflare_zone_setting.extraconlarp_org_ssl
  to   = module.managed_domains.cloudflare_zone_setting.extraconlarp_org_ssl
}

moved {
  from = cloudflare_zone_setting.interactiveliterature_org_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.interactiveliterature_org_always_use_https
}

moved {
  from = cloudflare_zone_setting.interactiveliterature_org_security_header
  to   = module.managed_domains.cloudflare_zone_setting.interactiveliterature_org_security_header
}

moved {
  from = cloudflare_zone_setting.interactiveliterature_org_ssl
  to   = module.managed_domains.cloudflare_zone_setting.interactiveliterature_org_ssl
}

moved {
  from = cloudflare_zone_setting.interconlarp_org_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.interconlarp_org_always_use_https
}

moved {
  from = cloudflare_zone_setting.interconlarp_org_security_header
  to   = module.managed_domains.cloudflare_zone_setting.interconlarp_org_security_header
}

moved {
  from = cloudflare_zone_setting.interconlarp_org_ssl
  to   = module.managed_domains.cloudflare_zone_setting.interconlarp_org_ssl
}

moved {
  from = cloudflare_zone_setting.larplibrary_org_ssl
  to   = module.managed_domains.cloudflare_zone_setting.larplibrary_org_ssl
}

moved {
  from = cloudflare_zone_setting.neilhosting_net_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.neilhosting_net_always_use_https
}

moved {
  from = cloudflare_zone_setting.neilhosting_net_security_header
  to   = module.managed_domains.cloudflare_zone_setting.neilhosting_net_security_header
}

moved {
  from = cloudflare_zone_setting.neilhosting_net_ssl
  to   = module.managed_domains.cloudflare_zone_setting.neilhosting_net_ssl
}

moved {
  from = cloudflare_zone_setting.occultopus_org_always_use_https
  to   = module.managed_domains.cloudflare_zone_setting.occultopus_org_always_use_https
}

moved {
  from = cloudflare_zone_setting.occultopus_org_security_header
  to   = module.managed_domains.cloudflare_zone_setting.occultopus_org_security_header
}

moved {
  from = cloudflare_zone_setting.occultopus_org_ssl
  to   = module.managed_domains.cloudflare_zone_setting.occultopus_org_ssl
}

moved {
  from = module.concentral_net_apex_redirect
  to   = module.managed_domains.module.concentral_net_apex_redirect
}

moved {
  from = module.concentral_net_convention_mx_forwardemail_receiving_domain
  to   = module.managed_domains.module.concentral_net_convention_mx_forwardemail_receiving_domain
}

moved {
  from = module.concentral_net_forwardemail_receiving_domain
  to   = module.managed_domains.module.concentral_net_forwardemail_receiving_domain
}

moved {
  from = module.extraconlarp_org_apex_redirect
  to   = module.managed_domains.module.extraconlarp_org_apex_redirect
}

moved {
  from = module.extraconlarp_org_convention_subdomain_2021_events_forwardemail_receiving_domain
  to   = module.managed_domains.module.extraconlarp_org_convention_subdomain_2021_events_forwardemail_receiving_domain
}

moved {
  from = module.extraconlarp_org_convention_subdomain_forwardemail_receiving_domain
  to   = module.managed_domains.module.extraconlarp_org_convention_subdomain_forwardemail_receiving_domain
}

moved {
  from = module.interactiveliterature_org_apex_redirect
  to   = module.managed_domains.module.interactiveliterature_org_apex_redirect
}

moved {
  from = module.interactiveliterature_org_convention_subdomain_forwardemail_receiving_domain
  to   = module.managed_domains.module.interactiveliterature_org_convention_subdomain_forwardemail_receiving_domain
}

moved {
  from = module.interactiveliterature_org_forwardemail_receiving_domain
  to   = module.managed_domains.module.interactiveliterature_org_forwardemail_receiving_domain
}

moved {
  from = module.interconlarp_org_cloudfront
  to   = module.managed_domains.module.interconlarp_org_cloudfront
}

moved {
  from = module.interconlarp_org_convention_subdomain_events_forwardemail_receiving_domain
  to   = module.managed_domains.module.interconlarp_org_convention_subdomain_events_forwardemail_receiving_domain
}

moved {
  from = module.interconlarp_org_convention_subdomain_forwardemail_receiving_domain
  to   = module.managed_domains.module.interconlarp_org_convention_subdomain_forwardemail_receiving_domain
}

moved {
  from = module.interconlarp_org_forwardemail_receiving_domain
  to   = module.managed_domains.module.interconlarp_org_forwardemail_receiving_domain
}

moved {
  from = module.interconlarp_org_redirect_subdomain
  to   = module.managed_domains.module.interconlarp_org_redirect_subdomain
}

moved {
  from = module.larplibrary_org_apex_redirect
  to   = module.managed_domains.module.larplibrary_org_apex_redirect
}

moved {
  from = module.larplibrary_org_forwardemail_receiving_domain
  to   = module.managed_domains.module.larplibrary_org_forwardemail_receiving_domain
}

moved {
  from = module.neilhosting_net_apex_redirect
  to   = module.managed_domains.module.neilhosting_net_apex_redirect
}

moved {
  from = module.neilhosting_net_forwardemail_receiving_domain
  to   = module.managed_domains.module.neilhosting_net_forwardemail_receiving_domain
}

moved {
  from = module.neilhosting_net_intercode_subdomain_forwardemail_receiving_domain
  to   = module.managed_domains.module.neilhosting_net_intercode_subdomain_forwardemail_receiving_domain
}

moved {
  from = module.old_interactiveliterature_org_cloudfront
  to   = module.managed_domains.module.old_interactiveliterature_org_cloudfront
}

moved {
  from = null_resource.interconlarp_org_cloudfront_invalidate
  to   = module.managed_domains.null_resource.interconlarp_org_cloudfront_invalidate
}

moved {
  from = aws_iam_role_policy.www_interactiveliterature_org_deploy_concurrency
  to   = module.neil_website_production.aws_iam_role_policy.www_interactiveliterature_org_deploy_concurrency
}

moved {
  from = module.www_interactiveliterature_org_sst_github_deployment
  to   = module.neil_website_production.module.www_interactiveliterature_org_sst_github_deployment
}

moved {
  from = aws_iam_access_key.larp_library
  to   = module.larp_library_production.aws_iam_access_key.larp_library
}

moved {
  from = aws_iam_group.larp_library
  to   = module.larp_library_production.aws_iam_group.larp_library
}

moved {
  from = aws_iam_user.larp_library
  to   = module.larp_library_production.aws_iam_user.larp_library
}

moved {
  from = aws_iam_user_group_membership.larp_library
  to   = module.larp_library_production.aws_iam_user_group_membership.larp_library
}

moved {
  from = aws_iam_group_policy.larp_library_s3
  to   = module.larp_library_production.aws_iam_group_policy.larp_library_s3
}

moved {
  from = aws_iam_role_policy.larp_library_deploy_read_uploads_bucket
  to   = module.larp_library_production.aws_iam_role_policy.larp_library_deploy_read_uploads_bucket
}

moved {
  from = aws_iam_role_policy.larp_library_deploy_sst_resources
  to   = module.larp_library_production.aws_iam_role_policy.larp_library_deploy_sst_resources
}

moved {
  from = aws_s3_bucket.larp_library_production
  to   = module.larp_library_production.aws_s3_bucket.larp_library
}

moved {
  from = aws_s3_bucket_acl.larp_library_production
  to   = module.larp_library_production.aws_s3_bucket_acl.larp_library
}

moved {
  from = aws_s3_bucket_cors_configuration.larp_library_production
  to   = module.larp_library_production.aws_s3_bucket_cors_configuration.larp_library
}

moved {
  from = aws_ssm_parameter.larp_library_better_auth_secret
  to   = module.larp_library_production.aws_ssm_parameter.larp_library_better_auth_secret
}

moved {
  from = aws_ssm_parameter.larp_library_database_url
  to   = module.larp_library_production.aws_ssm_parameter.larp_library_database_url
}

moved {
  from = aws_ssm_parameter.larp_library_copied_secret
  to   = module.larp_library_production.aws_ssm_parameter.larp_library_secret
}

moved {
  from = cloudflare_dns_record.assets_larplibrary_org
  to   = module.larp_library_production.cloudflare_dns_record.assets_larplibrary_org
}

moved {
  from = github_actions_secret.larp_library_fly_api_token
  to   = module.larp_library_production.github_actions_secret.larp_library_fly_api_token
}

moved {
  from = github_actions_secret.larp_library_sentry_auth_token
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_auth_token
}

moved {
  from = github_actions_secret.larp_library_sentry_org
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_org
}

moved {
  from = github_actions_secret.larp_library_sentry_project
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_project
}

moved {
  from = sentry_project.larp_library
  to   = module.larp_library_production.sentry_project.larp_library
}

moved {
  from = module.assets_larplibrary_org_cloudfront
  to   = module.larp_library_production.module.assets_larplibrary_org_cloudfront
}

moved {
  from = module.larp_library_better_auth_secret
  to   = module.larp_library_production.module.larp_library_better_auth_secret
}

moved {
  from = module.larp_library_database
  to   = module.larp_library_production.module.larp_library_database
}

moved {
  from = module.larp_library_sst_github_deployment
  to   = module.larp_library_production.module.larp_library_sst_github_deployment
}

moved {
  from = module.gamewrap_sst_github_deployment
  to   = module.game_wrap_production.module.gamewrap_sst_github_deployment
}

moved {
  from = aws_iam_role_policy.rotator_deploy_sst_resources
  to   = module.rotator_production.aws_iam_role_policy.rotator_deploy_sst_resources
}

moved {
  from = aws_ssm_parameter.rotator_better_auth_secret
  to   = module.rotator_production.aws_ssm_parameter.rotator_better_auth_secret
}

moved {
  from = aws_ssm_parameter.rotator_database_url
  to   = module.rotator_production.aws_ssm_parameter.rotator_database_url
}

moved {
  from = aws_ssm_parameter.rotator_sentry_dsn
  to   = module.rotator_production.aws_ssm_parameter.rotator_sentry_dsn
}

moved {
  from = aws_ssm_parameter.rotator_copied_secret
  to   = module.rotator_production.aws_ssm_parameter.rotator_secret
}

moved {
  from = github_actions_secret.rotator_sentry_auth_token
  to   = module.rotator_production.github_actions_secret.rotator_sentry_auth_token
}

moved {
  from = github_actions_secret.rotator_sentry_org
  to   = module.rotator_production.github_actions_secret.rotator_sentry_org
}

moved {
  from = github_actions_secret.rotator_sentry_project
  to   = module.rotator_production.github_actions_secret.rotator_sentry_project
}

moved {
  from = sentry_project.rotator
  to   = module.rotator_production.sentry_project.rotator
}

moved {
  from = module.rotator_better_auth_secret
  to   = module.rotator_production.module.rotator_better_auth_secret
}

moved {
  from = module.rotator_database
  to   = module.rotator_production.module.rotator_database
}

moved {
  from = module.rotator_sst_github_deployment
  to   = module.rotator_production.module.rotator_sst_github_deployment
}

moved {
  from = cloudflare_zone.intercon_cc
  to   = module.managed_domains.cloudflare_zone.intercon_cc
}

moved {
  from = aws_s3_bucket.intercon_cc
  to   = module.managed_domains.aws_s3_bucket.intercon_cc
}

moved {
  from = aws_s3_bucket_public_access_block.intercon_cc
  to   = module.managed_domains.aws_s3_bucket_public_access_block.intercon_cc
}

moved {
  from = aws_s3_bucket_policy.intercon_cc
  to   = module.managed_domains.aws_s3_bucket_policy.intercon_cc
}

moved {
  from = aws_s3_bucket_website_configuration.intercon_cc
  to   = module.managed_domains.aws_s3_bucket_website_configuration.intercon_cc
}

moved {
  from = cloudflare_dns_record.intercon_cc_apex_alias
  to   = module.managed_domains.cloudflare_dns_record.intercon_cc_apex_alias
}

moved {
  from = cloudflare_dns_record.www_intercon_cc_cname
  to   = module.managed_domains.cloudflare_dns_record.www_intercon_cc_cname
}

moved {
  from = module.neil_website_production.github_repository.www_interactiveliterature_org
  to   = github_repository.www_interactiveliterature_org
}

moved {
  from = module.neil_website_production.github_repository_vulnerability_alerts.www_interactiveliterature_org
  to   = github_repository_vulnerability_alerts.www_interactiveliterature_org
}

moved {
  from = module.larp_library_production.github_repository.larp_library
  to   = github_repository.larp_library
}

moved {
  from = module.larp_library_production.github_repository_vulnerability_alerts.larp_library
  to   = github_repository_vulnerability_alerts.larp_library
}

moved {
  from = module.rotator_production.github_repository.rotator
  to   = github_repository.rotator
}

moved {
  from = module.rotator_production.github_repository_vulnerability_alerts.rotator
  to   = github_repository_vulnerability_alerts.rotator
}

moved {
  from = module.game_wrap_production.github_repository.game_wrap
  to   = github_repository.game_wrap
}

moved {
  from = module.game_wrap_production.github_repository_vulnerability_alerts.game_wrap
  to   = github_repository_vulnerability_alerts.game_wrap
}

moved {
  from = module.rotator_production.github_actions_secret.rotator_sentry_org
  to   = module.rotator_production.github_actions_secret.rotator_sentry_org[0]
}

moved {
  from = module.rotator_production.github_actions_secret.rotator_sentry_project
  to   = module.rotator_production.github_actions_secret.rotator_sentry_project[0]
}

moved {
  from = module.rotator_production.github_actions_secret.rotator_sentry_auth_token
  to   = module.rotator_production.github_actions_secret.rotator_sentry_auth_token[0]
}

moved {
  from = module.larp_library_production.github_actions_secret.larp_library_fly_api_token
  to   = module.larp_library_production.github_actions_secret.larp_library_fly_api_token[0]
}

moved {
  from = module.larp_library_production.github_actions_secret.larp_library_sentry_org
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_org[0]
}

moved {
  from = module.larp_library_production.github_actions_secret.larp_library_sentry_project
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_project[0]
}

moved {
  from = module.larp_library_production.github_actions_secret.larp_library_sentry_auth_token
  to   = module.larp_library_production.github_actions_secret.larp_library_sentry_auth_token[0]
}
