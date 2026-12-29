# One deployment of Intercode on an ECS cluster: its web and worker services, their task definitions, roles, log group
# and memory alarms. Production (intercode.tf) and staging (modules/intercode_staging) both use it, so that they
# stay alike. The cluster, load balancer and target group belong to the caller.

terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    cloudflare = {
      source = "cloudflare/cloudflare"
    }
    github = {
      source = "integrations/github"
    }
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
    stripe = {
      source = "stripe/stripe"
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
  autoscaling_environment = var.service.autoscaling ? {
    ECS_CLUSTER        = var.cluster.name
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

