# One deployment of Intercode on an ECS cluster: its web and worker services, their task definitions, roles, log group
# and memory alarms. Production (intercode_ecs.tf) and staging (modules/intercode_staging) both use it, so that they
# stay alike. The cluster, load balancer and target group belong to the caller.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

locals {
  # What fly.toml's [env] sets, less what's in SSM (AWS_REGION), since ECS rejects a name given both ways. ECS injects
  # the SSM parameters itself, so CHAMBER_SERVICE is deliberately absent and bin/entrypoint.sh skips chamber.
  base_environment = {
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
  autoscaling_environment = var.autoscaling ? {
    ECS_CLUSTER        = var.cluster_name
    ECS_WEB_SERVICE    = "${var.name}_web"
    ECS_WORKER_SERVICE = "${var.name}_shoryuken"
  } : {}

  # Memory in MB. The alarm fires at 90% of the hard limit.
  #
  # CPU is a reservation out of an instance's 2048 units, not a limit. Without one, tasks are placed by memory alone and
  # four web tasks share one instance's two cores. At 640, an instance holds three web tasks and a worker, which is what a
  # deploy needs, and a fourth web task brings up another instance.
  processes = {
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

data "aws_ssm_parameters_by_path" "intercode" {
  path = var.ssm_path
}

resource "aws_cloudwatch_log_group" "intercode_ecs" {
  name              = "/ecs/${var.name}"
  retention_in_days = 30
}

# What ECS itself needs to start a task. The image is public on ghcr.io, so there are no registry permissions.
resource "aws_iam_role" "intercode_ecs_execution" {
  name               = "${var.iam_name_prefix}-execution"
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
      Resource = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/${var.name}/*"
    }]
  })
}

# What the running app may do with this role. Its other AWS access still comes from the access key in SSM.
resource "aws_iam_role" "intercode_ecs_task" {
  name               = "${var.iam_name_prefix}-task"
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

resource "aws_ecs_task_definition" "intercode" {
  for_each = local.processes

  family                   = "${var.name}_${each.key}"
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
    image             = var.image
    command           = each.value.command
    essential         = true
    cpu               = each.value.cpu
    memory            = each.value.memory
    memoryReservation = each.value.memory_reservation
    portMappings      = each.value.port_mappings
    healthCheck       = each.value.health_check
    environment = [
      for name, value in merge(local.base_environment, local.autoscaling_environment, var.extra_environment) :
      { name = name, value = value }
    ]
    secrets = [
      for index, name in data.aws_ssm_parameters_by_path.intercode.names :
      { name = basename(name), valueFrom = data.aws_ssm_parameters_by_path.intercode.arns[index] }
      if !contains(var.omitted_parameters, basename(name))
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
  for_each = local.processes

  task_definition = aws_ecs_task_definition.intercode[each.key].family
}

resource "aws_ecs_service" "intercode" {
  for_each = local.processes

  name    = "${var.name}_${each.key}"
  cluster = var.cluster_id
  # Whichever is newer of our revision and the latest release's, so that applying doesn't roll a release back
  task_definition = "${aws_ecs_task_definition.intercode[each.key].family}:${max(
    aws_ecs_task_definition.intercode[each.key].revision,
    data.aws_ecs_task_definition.intercode[each.key].revision,
  )}"
  desired_count = each.key == "web" ? var.web_count : var.worker_count

  # A deploy can fit one extra web task on the instance, but not an extra web task and an extra worker
  deployment_minimum_healthy_percent = each.key == "web" ? 100 : 0
  deployment_maximum_percent         = each.key == "web" ? 150 : 100

  health_check_grace_period_seconds = each.key == "web" ? 120 : null
  # Lets "aws ecs execute-command" open a shell in a running task. Tasks started before this was turned on need replacing.
  enable_execute_command = true

  # Tasks read their SSM parameters when they start, so replace them when a module changes one
  force_new_deployment = true
  triggers               = var.triggers

  capacity_provider_strategy {
    capacity_provider = var.capacity_provider_name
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
    for_each = each.key == "web" ? [var.target_group_arn] : []

    content {
      target_group_arn = load_balancer.value
      container_name   = "web"
      container_port   = 3000
    }
  }

  depends_on = [
    aws_iam_role_policy.intercode_ecs_execution_logs,
    aws_iam_role_policy.intercode_ecs_execution_ssm,
  ]
}

# Service memory utilization is measured against the reservation, not the hard limit, so 90% of the hard limit is more
# than 90% here. Maximum is the busiest single task.
resource "aws_cloudwatch_metric_alarm" "intercode_ecs_memory" {
  for_each = local.processes

  alarm_name          = "${var.name} ${each.key} memory near limit"
  alarm_description   = "A ${each.key} task is above 90% of its ${each.value.memory} MB hard limit."
  namespace           = "AWS/ECS"
  metric_name         = "MemoryUtilization"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 3
  comparison_operator = "GreaterThanThreshold"
  threshold           = 90 * each.value.memory / each.value.memory_reservation
  alarm_actions       = [var.alarm_sns_topic_arn]

  dimensions = {
    ClusterName = var.cluster_name
    ServiceName = aws_ecs_service.intercode[each.key].name
  }
}

