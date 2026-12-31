locals {
  intercon_letters = [
    "D", "E", "F", "G", "H", "I", "J", # the Chelmsford years, part I
    "K",                               # that one year in Waltham
    "L", "M", "N", "O",                # the Chelmsford years, part II
    "P",                               # that one year in Westborough
    "Q", "R", "S", "T", "U", "V", "W"  # the Warwick years
  ]
  interactiveliterature_org_intercode_subdomains = toset([
    "irongm",
    "nelco2018",
    "nelco2019",
    "nelco2020",
    "nelco-2026",
    "wbc2021",
    "wbc-2023",
    "wbc-2024",
    "wintercon2022",
    "lbc-2023",
    "lbc-2024",
    "lbc-2025",
    "lbc-2026"
  ])
  interactiveliterature_org_redirects = {
    "interactiveliterature.org"       = "www.interactiveliterature.org"
    "nelco.interactiveliterature.org" = "nelco2020.interactiveliterature.org"
    "wbc.interactiveliterature.org"   = "wbc-2024.interactiveliterature.org"
  }
}

resource "cloudflare_zone" "interactiveliterature_org" {
  account = {
    id = "9e36b5cabcd5529d3bd08131b7541c06"
  }
  name = "interactiveliterature.org"
}

resource "cloudflare_zone_setting" "interactiveliterature_org_ssl" {
  zone_id    = cloudflare_zone.interactiveliterature_org.id
  setting_id = "ssl"
  value      = "flexible"
}

resource "cloudflare_zone_setting" "interactiveliterature_org_always_use_https" {
  zone_id    = cloudflare_zone.interactiveliterature_org.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "interactiveliterature_org_security_header" {
  zone_id    = cloudflare_zone.interactiveliterature_org.id
  setting_id = "security_header"
  value = [{
    enabled            = true
    include_subdomains = true
    preload            = true
    max_age            = 31536000
  }]
}

resource "aws_s3_bucket" "interactiveliterature_org_wordpress_backups" {
  bucket = "interactiveliterature.org-wordpress-backups"
}

resource "aws_s3_bucket" "www_interactiveliterature_org" {
  bucket = "www.interactiveliterature.org"
}

resource "aws_s3_bucket_acl" "www_interactiveliterature_org" {
  bucket = aws_s3_bucket.www_interactiveliterature_org.bucket
  acl    = "public-read"
}

resource "aws_s3_bucket_website_configuration" "www_interactiveliterature_org" {
  bucket = aws_s3_bucket.www_interactiveliterature_org.bucket
  index_document {
    suffix = "index.html"
  }

  routing_rules = jsonencode(
    concat(
      [
        for letter in local.intercon_letters :
        {
          Condition = {
            HttpErrorCodeReturnedEquals = "404"
            KeyPrefixEquals             = letter
          }
          Redirect = {
            HostName       = "${lower(letter)}.interconlarp.org"
            Protocol       = "https"
            ReplaceKeyWith = ""
          }
        }
      ],
      [
        {
          Condition = {
            HttpErrorCodeReturnedEquals = "404"
            KeyPrefixEquals             = "Wiki"
          }
          Redirect = {
            HostName       = "drive.google.com"
            Protocol       = "https"
            ReplaceKeyWith = "drive/folders/1cw0RHoDGbtoy2i0YtU1aD3U-ww3rOcNN?usp=sharing"
          }
        },
      ]
    )
  )

}

module "interactiveliterature_org_apex_redirect" {
  for_each = local.interactiveliterature_org_redirects

  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_apex_redirect?ref=${var.neil_modules_ref}"

  zone_id                       = cloudflare_zone.interactiveliterature_org.id
  domain_name                   = each.key
  redirect_destination_hostname = each.value
  redirect_destination_protocol = "https"
  alternative_names             = []
}

module "interactiveliterature_org_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=${var.neil_modules_ref}"

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = "interactiveliterature.org"
  verification_code = var.forwardemail_verification_records_by_domain["interactiveliterature.org"]
}

# Served from the AWS load balancer through Cloudflare's proxy. A proxied CNAME can sit beside the MX records, since
# resolvers only ever see Cloudflare's addresses.
resource "cloudflare_dns_record" "interactiveliterature_org_convention_subdomain_aws" {
  for_each = local.interactiveliterature_org_intercode_subdomains

  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "${each.value}.interactiveliterature.org"
  type    = "CNAME"
  content = var.production_lb_dns_name
  proxied = true
  ttl     = 1
}

# The zone stays "flexible"; this overrides that for the hosts served from AWS.
resource "cloudflare_ruleset" "interactiveliterature_org_config" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "default"
  kind    = "zone"
  phase   = "http_config_settings"

  rules = [{
    description       = "Full (strict) TLS to the AWS load balancer"
    expression        = "http.host in {${join(" ", [for subdomain in sort(local.interactiveliterature_org_intercode_subdomains) : "\"${subdomain}.interactiveliterature.org\""])}}"
    action            = "set_config"
    action_parameters = { ssl = "strict" }
    enabled           = true
  }]
}

module "interactiveliterature_org_convention_subdomain_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=${var.neil_modules_ref}"
  for_each = setintersection(
    keys(var.forwardemail_verification_records_by_domain),
    [for subdomain in local.interactiveliterature_org_intercode_subdomains : "${subdomain}.interactiveliterature.org"]
  )

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = each.value
  verification_code = var.forwardemail_verification_records_by_domain[each.value]
}

module "interactiveliterature_org_convention_subdomain_events_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=${var.neil_modules_ref}"
  for_each = setintersection(
    keys(var.forwardemail_verification_records_by_domain),
    [for subdomain in local.interactiveliterature_org_intercode_subdomains : "${subdomain}.events.interactiveliterature.org"]
  )

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = "events.${each.value}"
  verification_code = var.forwardemail_verification_records_by_domain[each.value]
}


resource "cloudflare_dns_record" "interactiveliterature_org_old_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "old.interactiveliterature.org"
  type    = "CNAME"
  proxied = false
  content = module.old_interactiveliterature_org_cloudfront.cloudfront_distribution.domain_name
  ttl     = 1
}

module "old_interactiveliterature_org_cloudfront" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudfront_with_acm?ref=${var.neil_modules_ref}"

  domain_name                = "old.interactiveliterature.org"
  origin_id                  = "interactiveliterature-org-s3"
  origin_domain_name         = aws_s3_bucket_website_configuration.www_interactiveliterature_org.website_endpoint
  origin_protocol_policy     = "http-only"
  response_headers_policy_id = var.security_headers_policy_id
  zone_id                    = cloudflare_zone.interactiveliterature_org.id
  compress                   = true
}

resource "cloudflare_dns_record" "interactiveliterature_org_spf_record" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "interactiveliterature.org"
  type    = "TXT"
  content = "v=spf1 include:amazonses.com ~all"
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_google_site_verification_record" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "interactiveliterature.org"
  type    = "TXT"
  content = "google-site-verification=iP41tocP1AHGrYev0oaDM8YcwTtCEBYPA9dJddZZ6Yc"
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_listmonk_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "listmonk.interactiveliterature.org"
  type    = "CNAME"
  content = var.production_lb_dns_name
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_litform_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "litform.interactiveliterature.org"
  type    = "CNAME"
  content = "neinteractiveliterature.github.io"
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_wildcard_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "*.interactiveliterature.org"
  type    = "CNAME"
  content = var.production_lb_dns_name
  ttl     = 1
}

