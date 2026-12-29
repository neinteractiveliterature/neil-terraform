variable "cloudflare_email" {
  type    = string
  default = null
}

variable "cloudflare_api_key" {
  type      = string
  sensitive = true
  default   = null
}

provider "cloudflare" {
  email   = var.cloudflare_email
  api_key = var.cloudflare_api_key
}

resource "cloudflare_account" "neil" {
  name = "New England Interactive Literature"

  lifecycle {
    # Provider bug: Update function doesn't pass account_id to the API (v5.19.1)
    ignore_changes = all
  }
}

module "cloudflare_permissions" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_permissions?ref=${local.neil_modules_ref}"
}
