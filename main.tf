terraform {
  required_providers {
    archive = {
      source = "hashicorp/archive"
    }
    aws = {
      source = "hashicorp/aws"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "5.30.0"
    }
    github = {
      source = "integrations/github"
    }
    sentry = {
      source  = "jianyuan/sentry"
      version = "0.20.1"
    }
    null = {
      source = "hashicorp/null"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "1.27.0"
    }
    stripe = {
      source  = "stripe/stripe"
      version = "0.4.0"
    }
    twilio = {
      source  = "RJPearson94/twilio"
      version = "0.27.1"
    }
  }
  required_version = ">= 1.6"
}

# Personal credentials tied to an individual's own account (unscoped Cloudflare
# Global API Key, personal Sentry token) stay in secrets.auto.tfvars rather
# than SSM, so they aren't broadly readable by every AWS admin.


module "infrastructure_repo" {
  source = "./modules/infrastructure_repo"

  name                    = "neil-terraform"
  state_bucket_arn        = aws_s3_bucket.neil-terraform-state.arn
  plan_reviewer_username  = "nbudin"
  oidc_provider_arn       = module.github-oidc.oidc_provider_arn
  db_instance_resource_id = aws_db_instance.neil_production.resource_id
}

module "listmonk_production" {
  source = "./modules/listmonk"

  name                 = "listmonk-production"
  listmonk_image       = "listmonk/listmonk:v6.1.0"
  s3_bucket_name       = "neil-listmonk-production"
  ssm_parameter_prefix = "/listmonk_production/"
  ecs_cluster_id       = aws_ecs_cluster.neil_production.id
  # somewhat convoluted way of forcing a dependency on the provider association
  ecs_capacity_provider_name = one([
    for p in aws_ecs_cluster_capacity_providers.neil_production.capacity_providers :
    p if p == aws_ecs_capacity_provider.ec2.name
  ])
  vpc_id             = aws_vpc.main.id
  https_listener_arn = aws_lb_listener.https.arn
  db_host            = aws_db_instance.neil_production.address
  db_port            = aws_db_instance.neil_production.port
  db_name            = "listmonk_production"
  db_user            = "listmonk_production"

  depends_on = [
    aws_ecs_cluster_capacity_providers.neil_production
  ]
}
