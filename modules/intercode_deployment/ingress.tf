locals {
  intercode_alb_alarm_dimensions    = { LoadBalancer = try(var.ingress.load_balancer.arn_suffix, null) }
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


  # A wildcard and its apex share one validation record, so the apex is left out
  certificate_validations = {
    for pair in flatten([
      for key, certificate in var.ingress.managed_certificates : [
        for name in certificate.names : { certificate = key, name = name }
        if !contains(certificate.names, "*.${name}") && !contains(var.ingress.validation_records_published_elsewhere, name)
      ]
    ]) : pair.name => pair.certificate
  }
}

resource "aws_lb_target_group" "intercode" {
  name                 = replace(var.name, "_", "-")
  vpc_id               = var.vpc_id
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

resource "aws_cloudwatch_metric_alarm" "intercode_alb" {
  for_each = { for name, alarm in local.intercode_alb_alarms : name => alarm if var.ingress.load_balancer != null }

  alarm_name          = "${var.name} ${each.key}"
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
  count = var.ingress.load_balancer != null ? 1 : 0

  alarm_name          = "${var.name} slow responses"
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

resource "aws_acm_certificate" "intercode_managed" {
  for_each = var.ingress.managed_certificates

  domain_name               = each.value.names[0]
  subject_alternative_names = slice(each.value.names, 1, length(each.value.names))
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "cloudflare_dns_record" "intercode_certificate_validation" {
  for_each = local.certificate_validations

  zone_id = var.ingress.managed_certificates[each.value].zone_id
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
  for_each = var.ingress.managed_certificates

  certificate_arn = aws_acm_certificate.intercode_managed[each.key].arn

  depends_on = [cloudflare_dns_record.intercode_certificate_validation]
}

resource "aws_acm_certificate" "intercode_external" {
  for_each = toset(var.ingress.external_certificates)

  domain_name       = each.value
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}
