# Listmonk on the shared ECS cluster (ecs-cluster.tf). Its bucket and IAM user are in listmonk.tf.

locals {
  # Moves Listmonk between Fly and ECS: the ECS service runs only while this is true, and listmonk.interactiveliterature.org
  # points at whichever it is. Two copies against one database could each send the same campaign, so change this only
  # while none is scheduled or sending, and stop the Fly machine once the ECS task is serving.
  listmonk_on_ecs = true

  # Upgrading is a matter of changing this and applying. The new task upgrades the database before it starts serving.
  listmonk_image = "listmonk/listmonk:v6.1.0"

  # Created by hand, so that the password stays out of Terraform's state:
  #   aws ssm put-parameter --name /listmonk_production/db_password --type SecureString --value ...
  listmonk_db_password_parameter_arn = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/listmonk_production/db_password"
}

resource "aws_cloudwatch_log_group" "listmonk_ecs" {
  name              = "/ecs/listmonk_production"
  retention_in_days = 30
}

# What ECS itself needs to start the task. The image is public, so there are no registry permissions. The containers need
# no task role: Listmonk's S3 and SES access comes from the access key in its own settings.
resource "aws_iam_role" "listmonk_ecs_execution" {
  name               = "listmonk-ecs-execution"
  assume_role_policy = local.ecs_tasks_assume_role_policy
}

resource "aws_iam_role_policy" "listmonk_ecs_execution" {
  name = "start-task"
  role = aws_iam_role.listmonk_ecs_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.listmonk_ecs.arn}:*"
      },
      {
        Effect   = "Allow"
        Action   = "ssm:GetParameters"
        Resource = local.listmonk_db_password_parameter_arn
      },
    ]
  })
}

resource "aws_ecs_task_definition" "listmonk" {
  family                   = "listmonk_production"
  requires_compatibilities = ["EC2"]
  network_mode             = "bridge"
  execution_role_arn       = aws_iam_role.listmonk_ecs_execution.arn

  runtime_platform {
    cpu_architecture        = "ARM64"
    operating_system_family = "LINUX"
  }

  container_definitions = jsonencode([{
    name  = "listmonk"
    image = local.listmonk_image
    # The upgrade does nothing when the database is already current. It's Fly's release_command there.
    command   = ["sh", "-c", "./listmonk --upgrade --yes && exec ./listmonk"]
    essential = true
    # No CPU reservation, so that this doesn't take room a third Intercode web task needs on the same instance
    memory            = 384
    memoryReservation = 128
    portMappings      = [{ containerPort = 8080, hostPort = 0, protocol = "tcp" }]
    environment = [
      for name, value in {
        LISTMONK_app__address = "0.0.0.0:8080"
        LISTMONK_db__host     = aws_db_instance.neil_production.address
        LISTMONK_db__port     = tostring(aws_db_instance.neil_production.port)
        LISTMONK_db__user     = "listmonk_production"
        LISTMONK_db__database = "listmonk_production"
        LISTMONK_db__ssl_mode = "require"
      } : { name = name, value = value }
    ]
    secrets = [{ name = "LISTMONK_db__password", valueFrom = local.listmonk_db_password_parameter_arn }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.listmonk_ecs.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "listmonk"
        mode                  = "non-blocking"
        max-buffer-size       = "4m"
      }
    }
  }])
}

resource "aws_lb_target_group" "listmonk" {
  name                 = "listmonk-production"
  vpc_id               = aws_vpc.main.id
  port                 = 8080
  protocol             = "HTTP"
  target_type          = "instance"
  deregistration_delay = 30

  health_check {
    path    = "/health"
    matcher = "200"
  }
}

# Everything else on the listener goes to Intercode. The *.interactiveliterature.org certificate covers this hostname.
resource "aws_lb_listener_rule" "listmonk" {
  listener_arn = aws_lb_listener.https.arn
  priority     = 10

  condition {
    host_header {
      values = ["listmonk.interactiveliterature.org"]
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.listmonk.arn
  }
}

resource "aws_ecs_service" "listmonk" {
  name            = "listmonk_production"
  cluster         = aws_ecs_cluster.neil_production.id
  task_definition = aws_ecs_task_definition.listmonk.arn
  desired_count   = local.listmonk_on_ecs ? 1 : 0

  # Stops the old task before starting the new one, so there are never two sending campaigns. Deploys take a short outage.
  deployment_minimum_healthy_percent = 0
  deployment_maximum_percent         = 100

  health_check_grace_period_seconds = 60
  enable_execute_command            = false

  capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.ec2.name
    weight            = 1
  }

  ordered_placement_strategy {
    type  = "binpack"
    field = "memory"
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.listmonk.arn
    container_name   = "listmonk"
    container_port   = 8080
  }

  depends_on = [
    aws_ecs_cluster_capacity_providers.neil_production,
    aws_iam_role_policy.listmonk_ecs_execution,
    aws_lb_listener_rule.listmonk,
  ]
}
