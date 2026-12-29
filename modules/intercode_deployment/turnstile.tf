resource "cloudflare_turnstile_widget" "intercode" {
  count = var.turnstile == null ? 0 : 1

  account_id = var.turnstile.cloudflare_account_id
  name       = var.name
  domains    = var.turnstile.domains
  mode       = "managed"
}
