locals {
  hosted_org_subdomains = {
    "becon"      = aws_lb.neil_production.dns_name,
    "gbls"       = aws_lb.neil_production.dns_name,
    "tapestries" = aws_lb.neil_production.dns_name
  }

  neilhosting_net_intercode_subdomains = toset([
    "arisia-2024-beo"
  ])
}

resource "cloudflare_zone" "neilhosting_net" {
  account = {
    id = "9e36b5cabcd5529d3bd08131b7541c06"
  }
  name = "neilhosting.net"
}

resource "cloudflare_zone_setting" "neilhosting_net_ssl" {
  zone_id    = cloudflare_zone.neilhosting_net.id
  setting_id = "ssl"
  value      = "flexible"
}

resource "cloudflare_zone_setting" "neilhosting_net_always_use_https" {
  zone_id    = cloudflare_zone.neilhosting_net.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "neilhosting_net_security_header" {
  zone_id    = cloudflare_zone.neilhosting_net.id
  setting_id = "security_header"
  value = [{
    enabled            = true
    include_subdomains = true
    preload            = true
    max_age            = 31536000
  }]
}

module "neilhosting_net_apex_redirect" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_apex_redirect?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id = cloudflare_zone.neilhosting_net.id
  domain_name                   = "neilhosting.net"
  redirect_destination_hostname = "www.neilhosting.net"
  redirect_destination_protocol = "https"
  alternative_names             = []
}

module "neilhosting_net_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id = cloudflare_zone.neilhosting_net.id
  name              = "neilhosting.net"
  verification_code = module.forwardemail_receiving.verification_records_by_domain["neilhosting.net"]
}

module "neilhosting_net_intercode_subdomain_forwardemail_receiving_domain" {
  for_each = toset([for subdomain in local.neilhosting_net_intercode_subdomains : "${subdomain}.neilhosting.net"])
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id = cloudflare_zone.neilhosting_net.id
  name              = each.value
  verification_code = module.forwardemail_receiving.verification_records_by_domain[each.value]
}

resource "cloudflare_dns_record" "neilhosting_net_spf" {
  zone_id = cloudflare_zone.neilhosting_net.id
  name    = "neilhosting.net"
  type    = "TXT"
  content = "v=spf1 include:amazonses.com ~all"
  ttl     = 1
}

# Served from the AWS load balancer through Cloudflare's proxy. A proxied CNAME can sit beside the MX records, since
# resolvers only ever see Cloudflare's addresses.
resource "cloudflare_dns_record" "neilhosting_net_intercode_subdomain_aws" {
  for_each = local.neilhosting_net_intercode_subdomains

  zone_id = cloudflare_zone.neilhosting_net.id
  name    = "${each.value}.neilhosting.net"
  type    = "CNAME"
  content = aws_lb.neil_production.dns_name
  proxied = true
  ttl     = 1
}

# The zone stays "flexible"; this overrides that for the hosts served from AWS.
resource "cloudflare_ruleset" "neilhosting_net_config" {
  zone_id = cloudflare_zone.neilhosting_net.id
  name    = "default"
  kind    = "zone"
  phase   = "http_config_settings"

  rules = [{
    description       = "Full (strict) TLS to the AWS load balancer"
    expression        = "http.host in {${join(" ", [for subdomain in sort(local.neilhosting_net_intercode_subdomains) : "\"${subdomain}.neilhosting.net\""])}}"
    action            = "set_config"
    action_parameters = { ssl = "strict" }
    enabled           = true
  }]
}

resource "cloudflare_dns_record" "neilhosting_net_wildcard_cname" {
  zone_id = cloudflare_zone.neilhosting_net.id
  name    = "*.neilhosting.net"
  type    = "CNAME"
  content = aws_lb.neil_production.dns_name
  ttl     = 1
}

resource "cloudflare_dns_record" "neilhosting_net_www_acme_challenge_cname" {
  zone_id = cloudflare_zone.neilhosting_net.id
  name    = "_acme-challenge.www.neilhosting.net"
  type    = "CNAME"
  content = "www.neilhosting.net.j2o5oe.flydns.net"
  ttl     = 1
}

resource "cloudflare_dns_record" "neilhosting_net_hosted_orgs" {
  for_each = local.hosted_org_subdomains
  zone_id  = cloudflare_zone.neilhosting_net.id
  name     = "${each.key}.hosted.neilhosting.net"
  type     = "CNAME"
  content  = trimsuffix(each.value, ".")
  ttl      = 1
}
