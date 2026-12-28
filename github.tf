provider "github" {
  owner = "neinteractiveliterature"
}

# The account's GitHub OIDC provider, used by the app repositories' deploy roles. This repository's own CI
# deliberately has no AWS role: it is public, and reading the state bucket means reading every secret in it.
module "github-oidc" {
  source  = "terraform-module/github-oidc-provider/aws"
  version = "~> 1"

  create_oidc_provider = true
  create_oidc_role     = false
}
