resource "cloudflare_dns_record" "uploads_neilhosting_net" {
  zone_id = var.uploads.cloudflare_zone_id
  name    = var.uploads.domain_name
  type    = "CNAME"
  content = module.uploads_neilhosting_net_cloudfront.cloudfront_distribution.domain_name
  ttl     = 1
}

module "uploads_neilhosting_net_cloudfront" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudfront_with_acm?ref=${var.neil_modules_ref}"

  domain_name                = var.uploads.domain_name
  origin_id                  = "intercode"
  origin_domain_name         = var.intercode_host
  origin_protocol_policy     = "https-only"
  response_headers_policy_id = var.security_headers_policy_id
  zone_id                    = var.uploads.cloudflare_zone_id
  compress                   = true
}
