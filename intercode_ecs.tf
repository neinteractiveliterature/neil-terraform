# Intercode's production deployment, on the shared ECS cluster (ecs-cluster.tf). The services themselves come from
# modules/intercode_ecs, which staging (intercode_staging.tf) uses too.

module "intercode_ecs_production" {
  source = "./modules/intercode_ecs"

  name            = "intercode_production"
  iam_name_prefix = "intercode-ecs"
  cluster_id      = aws_ecs_cluster.neil_production.id
  # Read from the association, so that the services are created after it
  cluster_name           = aws_ecs_cluster_capacity_providers.neil_production.cluster_name
  capacity_provider_name = aws_ecs_capacity_provider.ec2.name
  # Read from the listener, so that the web service is created after the target group is attached to the load balancer
  target_group_arn    = aws_lb_listener.https.default_action[0].target_group_arn
  alarm_sns_topic_arn = module.intercode_aws_resources.alarm_sns_topic_arn
  ssm_path            = "/intercode_production"

  # Only the Fly app used these, and their parameters are being deleted. This can go once that has been applied; removing
  # both at once would build task definitions from the parameters as they were before, and a task can't start while its
  # definition names a parameter that doesn't exist.
  omitted_parameters = ["FLY_API_TOKEN", "FLY_METRICS_TOKEN", "FLY_ORG_SLUG"]

  # Lets the app's autoscaler set how many tasks each service runs
  autoscaling = true

  # Task counts the services are created with. Changing these doesn't affect existing services, since the autoscaler
  # owns their counts; use "aws ecs update-service --desired-count" instead.
  web_count    = 2
  worker_count = 1

  # Tasks read their SSM parameters when they start, so replace them when a module changes one
  triggers = {
    aws_resources_version = module.intercode_aws_resources.ssm_parameters_version
    sentry_version        = module.intercode_sentry.ssm_parameters_version
    forwardemail_version  = module.forwardemail_receiving.ssm_parameters_version
  }
}

locals {
  ecs_tasks_assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = { StringEquals = { "aws:SourceAccount" = data.aws_caller_identity.current.account_id } }
    }]
  })
}

data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

# For the intercode repository's release workflow: run release:perform as a one-off task, then redeploy the services
resource "aws_iam_role" "intercode_ecs_deploy" {
  name = "intercode-ecs-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github_actions.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com" }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = "repo:neinteractiveliterature/intercode:ref:refs/tags/*"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "intercode_ecs_deploy" {
  name = "deploy"
  role = aws_iam_role.intercode_ecs_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
        Resource = module.intercode_ecs_production.service_ids
      },
      {
        Effect    = "Allow"
        Action    = "ecs:RunTask"
        Resource  = "${module.intercode_ecs_production.web_task_definition_arn_without_revision}:*"
        Condition = { ArnEquals = { "ecs:cluster" = aws_ecs_cluster.neil_production.arn } }
      },
      {
        Effect    = "Allow"
        Action    = "ecs:DescribeTasks"
        Resource  = "arn:aws:ecs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:task/${aws_ecs_cluster.neil_production.name}/*"
        Condition = { ArnEquals = { "ecs:cluster" = aws_ecs_cluster.neil_production.arn } }
      },
      {
        # These actions don't support resource-level permissions
        Effect   = "Allow"
        Action   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition"]
        Resource = "*"
      },
      {
        Effect    = "Allow"
        Action    = "iam:PassRole"
        Resource  = module.intercode_ecs_production.role_arns
        Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
      },
    ]
  })
}

output "intercode_ecs_deploy_role_arn" {
  description = "ARN of the role the intercode release workflow assumes to deploy to ECS."
  value       = aws_iam_role.intercode_ecs_deploy.arn
}

# The release workflow's ecs-release job is skipped until this is set
resource "github_actions_variable" "intercode_ecs_deploy_role_arn" {
  repository    = github_repository.intercode.name
  variable_name = "ECS_DEPLOY_ROLE_ARN"
  value         = aws_iam_role.intercode_ecs_deploy.arn

  # The job needs its permissions as soon as it stops being skipped
  depends_on = [aws_iam_role_policy.intercode_ecs_deploy]
}

# Runs release:perform (database migrations and so on) as a one-off task before the ECS services are updated. The release
# workflow deploys to Fly after this, against the already migrated database.
resource "github_actions_variable" "intercode_ecs_run_release_task" {
  repository    = github_repository.intercode.name
  variable_name = "ECS_RUN_RELEASE_TASK"
  value         = "true"
}

# ---------------------------------------------------------------------------
# Load balancing and alarms
# ---------------------------------------------------------------------------

resource "aws_lb_target_group" "intercode" {
  name                 = "intercode-production"
  vpc_id               = aws_vpc.main.id
  port                 = 3000
  protocol             = "HTTP"
  target_type          = "instance"
  deregistration_delay = 30
  # Tasks aren't spread evenly across instances, and the ones sharing a busy instance are slower. This sends them less.
  load_balancing_algorithm_type = "least_outstanding_requests"

  health_check {
    path    = "/healthz"
    matcher = "200"
  }
}

# In unlimited mode a t4g never throttles; it bills for credits spent beyond what it can earn back
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_surplus_charged" {
  alarm_name          = "neil-production ECS CPU credits being billed"
  alarm_description   = "The ECS instances are using enough CPU to be charged for surplus credits."
  namespace           = "AWS/EC2"
  metric_name         = "CPUSurplusCreditsCharged"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [module.intercode_aws_resources.alarm_sns_topic_arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.ecs.name
  }
}

locals {
  intercode_alb_alarm_dimensions    = { LoadBalancer = aws_lb.neil_production.arn_suffix }
  intercode_target_alarm_dimensions = merge(local.intercode_alb_alarm_dimensions, { TargetGroup = aws_lb_target_group.intercode.arn_suffix })

  # In the 30 days to 2026-12-22, Fly's busiest five minutes had 8 server errors
  intercode_alb_alarms = {
    "app errors" = {
      description         = "The app returned more than 10 server errors in 5 minutes."
      metric_name         = "HTTPCode_Target_5XX_Count"
      dimensions          = local.intercode_target_alarm_dimensions
      statistic           = "Sum"
      period              = 300
      evaluation_periods  = 1
      comparison_operator = "GreaterThanThreshold"
      threshold           = 10
      treat_missing_data  = "notBreaching"
    }
    "load balancer errors" = {
      description         = "The load balancer itself answered more than 10 requests with a server error in 5 minutes, such as when no task can take them."
      metric_name         = "HTTPCode_ELB_5XX_Count"
      dimensions          = local.intercode_alb_alarm_dimensions
      statistic           = "Sum"
      period              = 300
      evaluation_periods  = 1
      comparison_operator = "GreaterThanThreshold"
      threshold           = 10
      treat_missing_data  = "notBreaching"
    }
    "unhealthy tasks" = {
      description         = "A web task has been failing the load balancer's health check for 5 minutes."
      metric_name         = "UnHealthyHostCount"
      dimensions          = local.intercode_target_alarm_dimensions
      statistic           = "Maximum"
      period              = 60
      evaluation_periods  = 5
      comparison_operator = "GreaterThanThreshold"
      threshold           = 0
      treat_missing_data  = "notBreaching"
    }
    "no healthy tasks" = {
      description         = "The load balancer has had no healthy web task for 2 minutes."
      metric_name         = "HealthyHostCount"
      dimensions          = local.intercode_target_alarm_dimensions
      statistic           = "Maximum"
      period              = 60
      evaluation_periods  = 2
      comparison_operator = "LessThanThreshold"
      threshold           = 1
      # With no tasks registered at all, the metric can stop arriving
      treat_missing_data = "breaching"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "intercode_alb" {
  for_each = local.intercode_alb_alarms

  alarm_name          = "intercode_production ${each.key}"
  alarm_description   = each.value.description
  namespace           = "AWS/ApplicationELB"
  metric_name         = each.value.metric_name
  dimensions          = each.value.dimensions
  statistic           = each.value.statistic
  period              = each.value.period
  evaluation_periods  = each.value.evaluation_periods
  comparison_operator = each.value.comparison_operator
  threshold           = each.value.threshold
  treat_missing_data  = each.value.treat_missing_data
  alarm_actions       = [module.intercode_aws_resources.alarm_sns_topic_arn]
}

# From 2026-11-23 to 2026-12-21, the 95th percentile of Fly's response times in any busy five minutes never passed 1.3
# seconds. Quieter periods are ignored, since a few slow reports would be enough to set it off.
resource "aws_cloudwatch_metric_alarm" "intercode_slow_responses" {
  alarm_name          = "intercode_production slow responses"
  alarm_description   = "More than 5% of requests have taken over 2 seconds for 10 minutes."
  comparison_operator = "GreaterThanThreshold"
  threshold           = 2
  evaluation_periods  = 2
  treat_missing_data  = "notBreaching"
  alarm_actions       = [module.intercode_aws_resources.alarm_sns_topic_arn]

  metric_query {
    id          = "busy_p95"
    expression  = "IF(requests >= 50, p95, 0)"
    label       = "95th percentile response time (seconds)"
    return_data = true
  }

  dynamic "metric_query" {
    for_each = { p95 = "p95", requests = "SampleCount" }

    content {
      id = metric_query.key

      metric {
        namespace   = "AWS/ApplicationELB"
        metric_name = "TargetResponseTime"
        dimensions  = local.intercode_target_alarm_dimensions
        period      = 300
        stat        = metric_query.value
      }
    }
  }
}

# ---------------------------------------------------------------------------
# Certificates, replacing the ones Fly issues. One per domain, so that one that can't validate doesn't block the rest.
# ---------------------------------------------------------------------------

locals {
  # Zones in our Cloudflare account, which Terraform can validate by itself. The first name is the certificate's main one.
  intercode_managed_certificates = {
    "neilhosting.net" = {
      zone_id = cloudflare_zone.neilhosting_net.id
      names   = ["*.neilhosting.net", "neilhosting.net"]
    }
    "concentral.net" = {
      zone_id = cloudflare_zone.concentral_net.id
      names   = ["*.concentral.net", "*.demo.concentral.net", "*.gbls.concentral.net"]
    }
    "extraconlarp.org" = {
      zone_id = cloudflare_zone.extraconlarp_org.id
      names   = ["*.extraconlarp.org"]
    }
    "interconlarp.org" = {
      zone_id = cloudflare_zone.interconlarp_org.id
      names   = ["*.interconlarp.org"]
    }
    "interactiveliterature.org" = {
      zone_id = cloudflare_zone.interactiveliterature_org.id
      names   = ["*.interactiveliterature.org"]
    }
    "occultopus.org" = {
      zone_id = cloudflare_zone.occultopus_org.id
      names   = ["*.occultopus.org"]
    }
  }

  # DNS for these is elsewhere, so someone has to add each one's validation record by hand (see the output below)
  intercode_external_certificates = toset([
    "*.beconlarp.com",
    "*.festivalofthelarps.com",
    "*.tapestrieslarp.org",
    "thepitch.aegames.org",
    "5pi-con.natbudin.com",
    "signups.greaterbostonlarpsociety.org",
  ])

  # Add a name here once its certificate has been issued, to have the load balancer serve it
  intercode_external_certificates_issued = toset([
    "*.beconlarp.com",
    "*.festivalofthelarps.com",
    "*.tapestrieslarp.org",
    "thepitch.aegames.org",
    "5pi-con.natbudin.com",
    "signups.greaterbostonlarpsociety.org",
  ])

  # ACM asks for the same record every time this account requests a certificate for a domain. The interconlarp.org
  # CloudFront certificate (module.interconlarp_org_cloudfront) already publishes this one for the apex, and Cloudflare
  # won't take a second copy. If that module goes, stop excluding it here, or the certificate won't renew.
  intercode_validation_records_published_elsewhere = toset(["*.interconlarp.org"])

  # A wildcard and its apex share one validation record, so the apex is left out
  intercode_certificate_validations = {
    for pair in flatten([
      for key, certificate in local.intercode_managed_certificates : [
        for name in certificate.names : { certificate = key, name = name }
        if !contains(certificate.names, "*.${name}") && !contains(local.intercode_validation_records_published_elsewhere, name)
      ]
    ]) : pair.name => pair.certificate
  }
}

resource "aws_acm_certificate" "intercode_managed" {
  for_each = local.intercode_managed_certificates

  domain_name               = each.value.names[0]
  subject_alternative_names = slice(each.value.names, 1, length(each.value.names))
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "cloudflare_dns_record" "intercode_certificate_validation" {
  for_each = local.intercode_certificate_validations

  zone_id = local.intercode_managed_certificates[each.value].zone_id
  name = trimsuffix(one([
    for option in aws_acm_certificate.intercode_managed[each.value].domain_validation_options :
    option.resource_record_name if option.domain_name == each.key
  ]), ".")
  content = trimsuffix(one([
    for option in aws_acm_certificate.intercode_managed[each.value].domain_validation_options :
    option.resource_record_value if option.domain_name == each.key
  ]), ".")
  type = "CNAME"
  ttl  = 1
}

resource "aws_acm_certificate_validation" "intercode_managed" {
  for_each = local.intercode_managed_certificates

  certificate_arn = aws_acm_certificate.intercode_managed[each.key].arn

  depends_on = [cloudflare_dns_record.intercode_certificate_validation]
}

resource "aws_acm_certificate" "intercode_external" {
  for_each = local.intercode_external_certificates

  domain_name       = each.value
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

output "intercode_external_certificate_validation_records" {
  description = "CNAME records to add by hand so that the externally-hosted domains' certificates can be issued."
  value = {
    for name, certificate in aws_acm_certificate.intercode_external :
    name => one(certificate.domain_validation_options)
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.neil_production.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.intercode_managed["neilhosting.net"].certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.intercode.arn
  }
}

resource "aws_lb_listener_certificate" "intercode" {
  for_each = merge(
    {
      for key, validation in aws_acm_certificate_validation.intercode_managed :
      key => validation.certificate_arn if key != "neilhosting.net"
    },
    {
      for name in local.intercode_external_certificates_issued :
      name => aws_acm_certificate.intercode_external[name].arn
    },
  )

  listener_arn    = aws_lb_listener.https.arn
  certificate_arn = each.value
}

# These moved into modules/intercode_ecs
moved {
  from = aws_cloudwatch_log_group.intercode_ecs
  to   = module.intercode_ecs_production.aws_cloudwatch_log_group.intercode_ecs
}

moved {
  from = aws_iam_role.intercode_ecs_execution
  to   = module.intercode_ecs_production.aws_iam_role.intercode_ecs_execution
}

moved {
  from = aws_iam_role_policy.intercode_ecs_execution_logs
  to   = module.intercode_ecs_production.aws_iam_role_policy.intercode_ecs_execution_logs
}

moved {
  from = aws_iam_role_policy.intercode_ecs_execution_ssm
  to   = module.intercode_ecs_production.aws_iam_role_policy.intercode_ecs_execution_ssm
}

moved {
  from = aws_iam_role.intercode_ecs_task
  to   = module.intercode_ecs_production.aws_iam_role.intercode_ecs_task
}

moved {
  from = aws_iam_role_policy.intercode_ecs_task_autoscaling
  to   = module.intercode_ecs_production.aws_iam_role_policy.intercode_ecs_task_autoscaling
}

moved {
  from = aws_iam_role_policy.intercode_ecs_task_exec
  to   = module.intercode_ecs_production.aws_iam_role_policy.intercode_ecs_task_exec
}

moved {
  from = aws_ecs_task_definition.intercode
  to   = module.intercode_ecs_production.aws_ecs_task_definition.intercode
}

moved {
  from = aws_ecs_service.intercode
  to   = module.intercode_ecs_production.aws_ecs_service.intercode
}

moved {
  from = aws_cloudwatch_metric_alarm.intercode_ecs_memory
  to   = module.intercode_ecs_production.aws_cloudwatch_metric_alarm.intercode_ecs_memory
}
