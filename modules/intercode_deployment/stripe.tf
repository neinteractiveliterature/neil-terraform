# Replaces the old Connect webhook endpoint (whose secret was a plain
# tfvar) with one Terraform can generate and rotate itself: creating a new
# stripe_webhook_endpoint gets a fresh secret directly from Stripe, and the
# old endpoint (whatever's currently configured for this URL/events in the
# Stripe dashboard) can be deleted by hand once this one's confirmed working
# — Stripe's API has no in-place secret rotation, only new-endpoint-new-secret.
resource "stripe_webhook_endpoint" "intercode_connect" {
  count = var.stripe != null ? 1 : 0

  url = "https://${var.intercode_host}/stripe_webhook/connect"
  enabled_events = [
    "account.application.authorized",
    "account.application.deauthorized",
    "account.updated",
  ]
  connect     = true
  description = "${var.name} Connect webhook (Terraform-managed)"
}

