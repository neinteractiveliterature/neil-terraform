terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    cloudflare = {
      source = "cloudflare/cloudflare"
    }
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
    random = {
      source = "hashicorp/random"
    }
    sentry = {
      source = "jianyuan/sentry"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}
