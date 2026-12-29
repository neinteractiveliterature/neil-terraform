# The shared ECS-on-EC2 cluster: one t4g.medium (arm64) normally, a second one whenever the running tasks don't fit on
# one, behind an Application Load Balancer in two availability zones.

locals {
  ecs_availability_zones = toset(["us-east-1a", "us-east-1b"])
  https_enabled          = var.load_balancer_enabled && var.ingress != null
}

data "aws_subnet" "ecs" {
  for_each = local.ecs_availability_zones

  vpc_id            = var.vpc_id
  availability_zone = each.value
  default_for_az    = true
}

data "aws_ssm_parameter" "ecs_ami" {
  name = "/aws/service/ecs/optimized-ami/amazon-linux-2023/arm64/recommended/image_id"
}

resource "aws_ecs_cluster" "this" {
  name = var.name
}

# ---------------------------------------------------------------------------
# Network: only the load balancer is reachable from the internet. (The VPC's default security group, which RDS uses,
# allows everything, so neither of these uses it.)
# ---------------------------------------------------------------------------

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb"
  description = "Public HTTP and HTTPS to the ${var.name} load balancer"
  vpc_id      = var.vpc_id

  # A security group's description can't be changed without replacing the group, which the load balancer is using
  lifecycle {
    ignore_changes = [description]
  }
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  for_each = toset(["80", "443"])

  security_group_id = aws_security_group.alb.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_egress_rule" "alb" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.ecs_instance.id
  ip_protocol                  = "tcp"
  from_port                    = 32768
  to_port                      = 65535
}

resource "aws_security_group" "ecs_instance" {
  name        = "${var.name}-ecs-instance"
  description = "ECS container instances: ephemeral ports from the load balancer, no SSH"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "ecs_instance_from_alb" {
  security_group_id            = aws_security_group.ecs_instance.id
  referenced_security_group_id = aws_security_group.alb.id
  ip_protocol                  = "tcp"
  from_port                    = 32768
  to_port                      = 65535
}

resource "aws_vpc_security_group_egress_rule" "ecs_instance" {
  security_group_id = aws_security_group.ecs_instance.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# ---------------------------------------------------------------------------
# Instances
# ---------------------------------------------------------------------------

resource "aws_iam_role" "ecs_instance" {
  name = "${var.name}-ecs-instance"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

# The second one is for shell access through Session Manager, since nothing opens SSH
resource "aws_iam_role_policy_attachment" "ecs_instance" {
  for_each = toset([
    "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role",
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
  ])

  role       = aws_iam_role.ecs_instance.name
  policy_arn = each.value
}

resource "aws_iam_instance_profile" "ecs_instance" {
  name = "${var.name}-ecs-instance"
  role = aws_iam_role.ecs_instance.name
}

resource "aws_launch_template" "ecs" {
  name                   = "${var.name}-ecs"
  image_id               = nonsensitive(data.aws_ssm_parameter.ecs_ami.value)
  instance_type          = "t4g.medium"
  update_default_version = true

  iam_instance_profile {
    arn = aws_iam_instance_profile.ecs_instance.arn
  }

  # Instances need a public address to reach ghcr.io and the AWS APIs without a NAT gateway
  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [aws_security_group.ecs_instance.id]
  }

  # 30 GB is the smallest the ECS-optimized AMI allows
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size = 30
      volume_type = "gp3"
      encrypted   = true
    }
  }

  credit_specification {
    cpu_credits = "unlimited"
  }

  # A hop limit of 1 keeps containers from reaching the instance's own credentials; they get their task role's instead
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = base64encode(<<-EOT
    #!/bin/bash
    echo "ECS_CLUSTER=${aws_ecs_cluster.this.name}" >> /etc/ecs/ecs.config
  EOT
  )

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${var.name}-ecs" }
  }
}

resource "aws_autoscaling_group" "ecs" {
  name     = "${var.name}-ecs"
  min_size = var.min_size
  # Room for Intercode's autoscaler maximum (10 web tasks and 2 workers, which take 4 instances). Deploys and release
  # tasks at that size have the 2 web tasks' worth of space left over.
  max_size            = 4
  vpc_zone_identifier = [for subnet in data.aws_subnet.ecs : subnet.id]
  health_check_type   = "EC2"

  launch_template {
    id      = aws_launch_template.ecs.id
    version = aws_launch_template.ecs.latest_version
  }

  # ECS sets the desired capacity from here on
  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "AmazonECSManaged"
    value               = true
    propagate_at_launch = true
  }
}

resource "aws_ecs_capacity_provider" "ec2" {
  name = "${var.name}-ec2"

  auto_scaling_group_provider {
    auto_scaling_group_arn         = aws_autoscaling_group.ecs.arn
    managed_draining               = "ENABLED"
    managed_termination_protection = "DISABLED"

    managed_scaling {
      status          = "ENABLED"
      target_capacity = 100
    }
  }
}

resource "aws_ecs_cluster_capacity_providers" "this" {
  cluster_name       = aws_ecs_cluster.this.name
  capacity_providers = [aws_ecs_capacity_provider.ec2.name]

  default_capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.ec2.name
    weight            = 1
  }
}

# ---------------------------------------------------------------------------
# Load balancer. Its certificates and target groups belong to the apps (see modules/intercode_deployment).
# ---------------------------------------------------------------------------

resource "aws_lb" "this" {
  count = var.load_balancer_enabled ? 1 : 0

  name               = var.name
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = [for subnet in data.aws_subnet.ecs : subnet.id]
}

resource "aws_lb_listener" "http" {
  count = var.load_balancer_enabled ? 1 : 0

  load_balancer_arn = aws_lb.this[0].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

resource "aws_lb_listener" "https" {
  count = local.https_enabled ? 1 : 0

  load_balancer_arn = aws_lb.this[0].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.ingress.certificates[var.ingress.default.certificate_key]

  default_action {
    type             = "forward"
    target_group_arn = var.ingress.default.target_group_arn
  }
}

resource "aws_lb_listener_certificate" "this" {
  for_each = local.https_enabled ? {
    for key, arn in var.ingress.certificates : key => arn
    if key != var.ingress.default.certificate_key
  } : {}

  listener_arn    = aws_lb_listener.https[0].arn
  certificate_arn = each.value
}

resource "aws_lb_listener_rule" "this" {
  for_each = local.https_enabled ? var.ingress.rules : {}

  listener_arn = aws_lb_listener.https[0].arn
  priority     = each.value.priority

  condition {
    host_header {
      values = each.value.hostnames
    }
  }

  action {
    type             = "forward"
    target_group_arn = each.value.target_group_arn
  }
}

# The t4g instances run in "unlimited" credit mode, so sustained load costs extra instead of slowing them down. Says when
# that passes about $1 a day (60 credits are one vCPU-hour, billed at $0.04).
resource "aws_cloudwatch_metric_alarm" "ecs_surplus_cpu_charges" {
  alarm_name          = "${var.name} ECS surplus CPU charges"
  alarm_description   = "The ECS instances have been billed for more than 1500 surplus CPU credits (about $1) in a day."
  namespace           = "AWS/EC2"
  metric_name         = "CPUSurplusCreditsCharged"
  dimensions          = { AutoScalingGroupName = aws_autoscaling_group.ecs.name }
  statistic           = "Sum"
  period              = 86400
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 1500
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarms_sns_topic_arn]
}

# In unlimited mode a t4g never throttles; it bills for credits spent beyond what it can earn back
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_credits_billed" {
  alarm_name          = "${var.name} ECS CPU credits being billed"
  alarm_description   = "The ECS instances are using enough CPU to be charged for surplus credits."
  namespace           = "AWS/EC2"
  metric_name         = "CPUSurplusCreditsCharged"
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  comparison_operator = "GreaterThanThreshold"
  threshold           = 0
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarms_sns_topic_arn]

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.ecs.name
  }
}
