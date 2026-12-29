terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    twilio = {
      source = "RJPearson94/twilio"
    }
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
