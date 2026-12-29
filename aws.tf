# Null in CI, where credentials come from the environment
variable "aws_profile" {
  type    = string
  default = null
}

provider "aws" {
  region  = "us-east-1"
  profile = var.aws_profile
}

# Explicit us-east-1 alias required by modules that deploy Lambda@Edge
provider "aws" {
  alias   = "us_east_1"
  region  = "us-east-1"
  profile = var.aws_profile
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
