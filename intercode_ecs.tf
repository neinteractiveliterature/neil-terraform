# Intercode's production deployment, on the shared ECS cluster (ecs-cluster.tf). The Fly app still serves web requests for
# the hosts that haven't moved yet, against the same database. Nothing here changes where any hostname points.

locals {
  intercode_ecs_image = "ghcr.io/neinteractiveliterature/intercode:latest"

  # Lets the app's autoscaler set how many tasks each service runs
  intercode_ecs_autoscaling = true

  # Task counts the services are created with. Changing these doesn't affect existing services, since the autoscaler
  # owns their counts; use "aws ecs update-service --desired-count" instead.
  intercode_ecs_web_count = 2

  # These run all of production's background jobs; Fly has no workers
  intercode_ecs_worker_count = 1

  # What fly.toml's [env] sets, less what's in SSM (AWS_REGION), since ECS rejects a name given both ways. ECS injects
  # the SSM parameters itself, so CHAMBER_SERVICE is deliberately absent and bin/entrypoint.sh skips chamber.
  intercode_ecs_environment = {
    JSON_LOGGING             = "1"
    MALLOC_ARENA_MAX         = "2"
    RACK_ENV                 = "production"
    RAILS_ENV                = "production"
    RAILS_LOG_TO_STDOUT      = "enabled"
    RAILS_MAX_THREADS        = "3"
    RAILS_SERVE_STATIC_FILES = "enabled"
    RUBY_YJIT_ENABLE         = "1"
    WEB_CONCURRENCY          = "0"

    # Which GraphQL execution engine to use (app/services/graphql_execution.rb). These are Fly secrets there.
    GRAPHQL_EXECUTION_COMPARE_RATE   = "0.05"
    GRAPHQL_EXECUTION_NEXT           = "1"
    GRAPHQL_EXECUTION_NEXT_MUTATIONS = "1"
  }

  # What the app's ECS hosting adapter needs. Without these it leaves the services alone.
  intercode_ecs_autoscaling_environment = local.intercode_ecs_autoscaling ? {
    ECS_CLUSTER        = aws_ecs_cluster.neil_production.name
    ECS_WEB_SERVICE    = "intercode_production_web"
    ECS_WORKER_SERVICE = "intercode_production_shoryuken"
  } : {}

  # Memory in MB. The alarm fires at 90% of the hard limit.
  #
  # CPU is a reservation out of an instance's 2048 units, not a limit. Without one, tasks are placed by memory alone and
  # four web tasks share one instance's two cores. At 640, an instance holds three web tasks and a worker, which is what a
  # deploy needs, and a fourth web task brings up another instance.
  intercode_ecs_processes = {
    web = {
      command            = ["bundle", "exec", "bin/rails", "server", "-p", "3000", "-b", "0.0.0.0"]
      cpu                = 640
      memory             = 1280
      memory_reservation = 900
      port_mappings      = [{ containerPort = 3000, hostPort = 0, protocol = "tcp" }]
      # The load balancer checks the same path. This one also shows each task's health in ECS.
      health_check = {
        command     = ["CMD-SHELL", "curl -fsS -o /dev/null http://localhost:3000/healthz || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 120
      }
    }
    shoryuken = {
      command            = ["bundle", "exec", "shoryuken", "--rails", "-C", "config/shoryuken.yml"]
      cpu                = 128
      memory             = 768
      memory_reservation = 700
      port_mappings      = []
      # The app touches a file per queue each time it polls that queue (lib/intercode/shoryuken_heartbeat.rb). Unhealthy if
      # any has stopped updating. A queue whose threads are all busy isn't polled, hence the generous 15 minutes.
      health_check = {
        command     = ["CMD-SHELL", "test -n \"$(find /tmp/shoryuken-heartbeat -type f)\" && test -z \"$(find /tmp/shoryuken-heartbeat -type f -mmin +15)\" || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 120
      }
    }
  }
}

# Every parameter under the app's path becomes an environment variable of the same name, except the ones left out below.
# A parameter added later reaches the app at the next apply.
data "aws_ssm_parameters_by_path" "intercode" {
  path = "/intercode_production"
}

resource "aws_cloudwatch_log_group" "intercode_ecs" {
  name              = "/ecs/intercode_production"
  retention_in_days = 30
}

locals {
  # Only the Fly app used these. They are left out of the tasks before being deleted, since a task can't start while its
  # definition names a parameter that doesn't exist.
  intercode_ecs_omitted_parameters = ["FLY_API_TOKEN", "FLY_METRICS_TOKEN", "FLY_ORG_SLUG"]
}

# ---------------------------------------------------------------------------
# IAM
# ---------------------------------------------------------------------------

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

# What ECS itself needs to start a task. The image is public on ghcr.io, so there are no registry permissions.
resource "aws_iam_role" "intercode_ecs_execution" {
  name               = "intercode-ecs-execution"
  assume_role_policy = local.ecs_tasks_assume_role_policy
}

resource "aws_iam_role_policy" "intercode_ecs_execution_logs" {
  name = "write-logs"
  role = aws_iam_role.intercode_ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
      Resource = "${aws_cloudwatch_log_group.intercode_ecs.arn}:*"
    }]
  })
}

# The containers need no task role: the app's S3, SQS, SES and RDS access comes from the IAM user whose keys are among
# its SSM parameters.
resource "aws_iam_role_policy" "intercode_ecs_execution_ssm" {
  name = "read-secrets"
  role = aws_iam_role.intercode_ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "ssm:GetParameters"
      Resource = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/intercode_production/*"
    }]
  })
}

data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

# What the running app may do with this role. Its other AWS access still comes from the access key in SSM.
resource "aws_iam_role" "intercode_ecs_task" {
  name               = "intercode-ecs-task"
  assume_role_policy = local.ecs_tasks_assume_role_policy
}

resource "aws_iam_role_policy" "intercode_ecs_task_autoscaling" {
  name = "autoscaling"
  role = aws_iam_role.intercode_ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
      Resource = [for service in aws_ecs_service.intercode : service.id]
    }]
  })
}

# The channels that ECS Exec sends shell sessions over. None of these actions can be limited to particular resources.
resource "aws_iam_role_policy" "intercode_ecs_task_exec" {
  name = "exec"
  role = aws_iam_role.intercode_ecs_task.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssmmessages:CreateControlChannel",
        "ssmmessages:CreateDataChannel",
        "ssmmessages:OpenControlChannel",
        "ssmmessages:OpenDataChannel",
      ]
      Resource = "*"
    }]
  })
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
        Resource = [for service in aws_ecs_service.intercode : service.id]
      },
      {
        Effect    = "Allow"
        Action    = "ecs:RunTask"
        Resource  = "${aws_ecs_task_definition.intercode["web"].arn_without_revision}:*"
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
        Resource  = [aws_iam_role.intercode_ecs_execution.arn, aws_iam_role.intercode_ecs_task.arn]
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
# Tasks and services
# ---------------------------------------------------------------------------

resource "aws_ecs_task_definition" "intercode" {
  for_each = local.intercode_ecs_processes

  family                   = "intercode_production_${each.key}"
  requires_compatibilities = ["EC2"]
  network_mode             = "bridge"
  execution_role_arn       = aws_iam_role.intercode_ecs_execution.arn
  task_role_arn            = aws_iam_role.intercode_ecs_task.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name              = each.key
    image             = local.intercode_ecs_image
    command           = each.value.command
    essential         = true
    cpu               = each.value.cpu
    memory            = each.value.memory
    memoryReservation = each.value.memory_reservation
    portMappings      = each.value.port_mappings
    healthCheck       = each.value.health_check
    environment = [
      for name, value in merge(local.intercode_ecs_environment, local.intercode_ecs_autoscaling_environment) :
      { name = name, value = value }
    ]
    secrets = [
      for index, name in data.aws_ssm_parameters_by_path.intercode.names :
      { name = basename(name), valueFrom = data.aws_ssm_parameters_by_path.intercode.arns[index] }
      if !contains(local.intercode_ecs_omitted_parameters, basename(name))
    ]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.intercode_ecs.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "intercode"
        mode                  = "non-blocking"
        max-buffer-size       = "4m"
      }
    }
  }])
}

# The latest revision, which is often one the release workflow registered
data "aws_ecs_task_definition" "intercode" {
  for_each = local.intercode_ecs_processes

  task_definition = aws_ecs_task_definition.intercode[each.key].family
}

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

resource "aws_ecs_service" "intercode" {
  for_each = local.intercode_ecs_processes

  name    = "intercode_production_${each.key}"
  cluster = aws_ecs_cluster.neil_production.id
  # Whichever is newer of our revision and the latest release's, so that applying doesn't roll a release back
  task_definition = "${aws_ecs_task_definition.intercode[each.key].family}:${max(
    aws_ecs_task_definition.intercode[each.key].revision,
    data.aws_ecs_task_definition.intercode[each.key].revision,
  )}"
  desired_count = each.key == "web" ? local.intercode_ecs_web_count : local.intercode_ecs_worker_count

  # A deploy can fit one extra web task on the instance, but not an extra web task and an extra worker
  deployment_minimum_healthy_percent = each.key == "web" ? 100 : 0
  deployment_maximum_percent         = each.key == "web" ? 150 : 100

  health_check_grace_period_seconds = each.key == "web" ? 120 : null
  # Lets "aws ecs execute-command" open a shell in a running task. Tasks started before this was turned on need replacing.
  enable_execute_command = true

  # Tasks read their SSM parameters when they start, so replace them when a module changes one
  force_new_deployment = true
  triggers = {
    aws_resources_version = module.intercode_aws_resources.ssm_parameters_version
    sentry_version        = module.intercode_sentry.ssm_parameters_version
    forwardemail_version  = module.forwardemail_receiving.ssm_parameters_version
  }

  capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.ec2.name
    weight            = 1
  }

  # Pack tasks onto as few instances as possible, so that extra ones empty out and can be removed after scaling down.
  # Spreading them would leave the remaining web tasks on separate instances.
  ordered_placement_strategy {
    type  = "binpack"
    field = "memory"
  }

  lifecycle {
    ignore_changes = [desired_count]
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  dynamic "load_balancer" {
    for_each = each.key == "web" ? [aws_lb_target_group.intercode.arn] : []

    content {
      target_group_arn = load_balancer.value
      container_name   = "web"
      container_port   = 3000
    }
  }

  depends_on = [
    aws_ecs_cluster_capacity_providers.neil_production,
    aws_iam_role_policy.intercode_ecs_execution_logs,
    aws_iam_role_policy.intercode_ecs_execution_ssm,
    aws_lb_listener.https,
  ]
}

# ---------------------------------------------------------------------------
# Alarms
# ---------------------------------------------------------------------------

# Service memory utilization is measured against the reservation, not the hard limit, so 90% of the hard limit is more
# than 90% here. Maximum is the busiest single task.
resource "aws_cloudwatch_metric_alarm" "intercode_ecs_memory" {
  for_each = local.intercode_ecs_processes

  alarm_name          = "intercode_production ${each.key} memory near limit"
  alarm_description   = "A ${each.key} task is above 90% of its ${each.value.memory} MB hard limit."
  namespace           = "AWS/ECS"
  metric_name         = "MemoryUtilization"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 3
  comparison_operator = "GreaterThanThreshold"
  threshold           = 90 * each.value.memory / each.value.memory_reservation
  alarm_actions       = [module.intercode_aws_resources.alarm_sns_topic_arn]

  dimensions = {
    ClusterName = aws_ecs_cluster.neil_production.name
    ServiceName = aws_ecs_service.intercode[each.key].name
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
