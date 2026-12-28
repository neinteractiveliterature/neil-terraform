# Staging's own cluster, instances and load balancer, set up like production's (ecs-cluster.tf) so that scaling behaves
# the same way without moving production's instances. The security groups and instance role are production's.

resource "aws_ecs_cluster" "staging" {
  name = "neil-staging"
}

resource "aws_launch_template" "staging" {
  name                   = "neil-staging-ecs"
  image_id               = var.ami_id
  instance_type          = "t4g.medium"
  update_default_version = true

  iam_instance_profile {
    arn = var.instance_profile_arn
  }

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [var.instance_security_group_id]
  }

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

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = base64encode(<<-EOT
    #!/bin/bash
    echo "ECS_CLUSTER=${aws_ecs_cluster.staging.name}" >> /etc/ecs/ecs.config
  EOT
  )

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "neil-staging-ecs" }
  }
}

resource "aws_autoscaling_group" "staging" {
  name = "neil-staging-ecs"
  # No instances while no tasks are wanted
  min_size            = 0
  max_size            = 4
  vpc_zone_identifier = var.subnet_ids
  health_check_type   = "EC2"

  launch_template {
    id      = aws_launch_template.staging.id
    version = aws_launch_template.staging.latest_version
  }

  lifecycle {
    ignore_changes = [desired_capacity]
  }

  tag {
    key                 = "AmazonECSManaged"
    value               = true
    propagate_at_launch = true
  }
}

resource "aws_ecs_capacity_provider" "staging" {
  name = "neil-staging-ec2"

  auto_scaling_group_provider {
    auto_scaling_group_arn         = aws_autoscaling_group.staging.arn
    managed_draining               = "ENABLED"
    managed_termination_protection = "DISABLED"

    managed_scaling {
      status          = "ENABLED"
      target_capacity = 100
    }
  }
}

resource "aws_ecs_cluster_capacity_providers" "staging" {
  cluster_name       = aws_ecs_cluster.staging.name
  capacity_providers = [aws_ecs_capacity_provider.staging.name]

  default_capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.staging.name
    weight            = 1
  }
}

resource "aws_lb" "staging" {
  count = var.load_balancer_enabled ? 1 : 0

  name               = "neil-staging"
  load_balancer_type = "application"
  security_groups    = [var.alb_security_group_id]
  subnets            = var.subnet_ids
}

resource "aws_lb_listener" "http" {
  count = var.load_balancer_enabled ? 1 : 0

  load_balancer_arn = aws_lb.staging[0].arn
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

resource "aws_lb_target_group" "staging" {
  name                          = "intercode-staging"
  vpc_id                        = var.vpc_id
  port                          = 3000
  protocol                      = "HTTP"
  target_type                   = "instance"
  deregistration_delay          = 30
  load_balancing_algorithm_type = "least_outstanding_requests"

  health_check {
    path    = "/healthz"
    matcher = "200"
  }
}

resource "aws_lb_listener" "https" {
  count = var.load_balancer_enabled ? 1 : 0

  load_balancer_arn = aws_lb.staging[0].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate_validation.staging.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.staging.arn
  }
}

# ---------------------------------------------------------------------------
# Names and certificate. The records aren't proxied, since Cloudflare's free certificate doesn't cover a second level
# of subdomain.
# ---------------------------------------------------------------------------

resource "cloudflare_dns_record" "staging" {
  for_each = toset(var.load_balancer_enabled ? ["staging.neilhosting.net", "*.staging.neilhosting.net"] : [])

  zone_id = var.cloudflare_zone_id
  name    = each.value
  type    = "CNAME"
  content = aws_lb.staging[0].dns_name
  proxied = false
  ttl     = 1
}

resource "aws_acm_certificate" "staging" {
  domain_name               = "*.staging.neilhosting.net"
  subject_alternative_names = ["staging.neilhosting.net"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# The wildcard and its apex share one validation record
resource "cloudflare_dns_record" "staging_certificate_validation" {
  zone_id = var.cloudflare_zone_id
  name = trimsuffix(one([
    for option in aws_acm_certificate.staging.domain_validation_options :
    option.resource_record_name if option.domain_name == "*.staging.neilhosting.net"
  ]), ".")
  content = trimsuffix(one([
    for option in aws_acm_certificate.staging.domain_validation_options :
    option.resource_record_value if option.domain_name == "*.staging.neilhosting.net"
  ]), ".")
  type = "CNAME"
  ttl  = 1
}

resource "aws_acm_certificate_validation" "staging" {
  certificate_arn = aws_acm_certificate.staging.arn

  depends_on = [cloudflare_dns_record.staging_certificate_validation]
}
