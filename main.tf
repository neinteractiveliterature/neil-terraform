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


