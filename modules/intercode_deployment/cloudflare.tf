resource "cloudflare_turnstile_widget" "intercode" {
  account_id = var.cloudflare_account_id
  name       = var.name
  domains    = var.turnstile_domains
  mode       = "managed"
}
