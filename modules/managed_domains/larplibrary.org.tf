

resource "cloudflare_zone" "larplibrary_org" {
  account = {
    id = var.cloudflare_account_id
  }
  name = "larplibrary.org"
}

# The apex redirect's origin is an S3 website, which only speaks HTTP, so Cloudflare can't connect to it over HTTPS.
# www isn't proxied through Cloudflare, so this doesn't affect it.
resource "cloudflare_zone_setting" "larplibrary_org_ssl" {
  zone_id    = cloudflare_zone.larplibrary_org.id
  setting_id = "ssl"
  value      = "flexible"
}

module "larplibrary_org_apex_redirect" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_apex_redirect?ref=${var.neil_modules_ref}"

  zone_id                       = cloudflare_zone.larplibrary_org.id
  domain_name                   = "larplibrary.org"
  redirect_destination_hostname = "www.larplibrary.org"
  redirect_destination_protocol = "https"
  alternative_names             = []
}

resource "cloudflare_dns_record" "larplibrary_org_spf" {
  zone_id = cloudflare_zone.larplibrary_org.id
  name    = "larplibrary.org"
  type    = "TXT"
  content = "v=spf1 include:amazonses.com ~all"
  ttl     = 1
}

module "larplibrary_org_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=${var.neil_modules_ref}"

  zone_id           = cloudflare_zone.larplibrary_org.id
  name              = "larplibrary.org"
  verification_code = var.forwardemail_verification_records_by_domain["larplibrary.org"]
}
