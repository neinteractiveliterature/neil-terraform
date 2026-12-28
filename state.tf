terraform {
  backend "s3" {
    region       = "us-east-1"
    bucket       = "neil-terraform-state"
    key          = "terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Replaces secrets.auto.tfvars: each secret currently passed in as a plain
# tfvar lives here instead, as a SecureString under /neil-terraform/<name>.
# aws_profile itself can't move here — it's what authenticates this very
# provider, so it has to stay a plain variable.
data "aws_ssm_parameters_by_path" "neil_terraform_secrets" {
  path      = "/neil-terraform"
  recursive = true
}

locals {
  secrets = zipmap(
    [for name in data.aws_ssm_parameters_by_path.neil_terraform_secrets.names : trimprefix(name, "/neil-terraform/")],
    data.aws_ssm_parameters_by_path.neil_terraform_secrets.values
  )
}

resource "aws_s3_bucket" "neil-terraform-state" {
  bucket = "neil-terraform-state"
}

resource "aws_s3_bucket_server_side_encryption_configuration" "neil-terraform-state" {
  bucket = aws_s3_bucket.neil-terraform-state.bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_versioning" "neil-terraform-state" {
  bucket = aws_s3_bucket.neil-terraform-state.bucket
  versioning_configuration {
    status = "Enabled"
  }
}
