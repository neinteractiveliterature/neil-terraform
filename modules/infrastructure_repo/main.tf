terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    github = {
      source = "integrations/github"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "github_repository" "this" {
  name             = var.name
  description      = "Infrastructure-as-code setup for NEIL"
  allow_auto_merge = true
  has_issues       = true
  has_projects     = true
  has_wiki         = true
}
