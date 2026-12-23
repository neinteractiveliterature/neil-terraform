locals {
  concentral_net_cnames = {
    "*"                    = aws_lb.neil_production.dns_name
    "*.demo"               = aws_lb.neil_production.dns_name
    "*.gbls"               = aws_lb.neil_production.dns_name
    "_acme-challenge"      = "concentral.net.j2o5oe.flydns.net"
    "_acme-challenge.demo" = "demo.concentral.net.j2o5oe.flydns.net"
    "_acme-challenge.gbls" = "gbls.concentral.net.j2o5oe.flydns.net"
    "bridgewater2012"      = "bridgewater2012.concentral.net.s3-website-us-east-1.amazonaws.com."
    "miskatonic2012"       = "miskatonic2012.concentral.net.s3-website-us-east-1.amazonaws.com."
  }

  concentral_net_redirects = {
    "concentral.net"                    = "www.concentral.net"
    "dicebubble.concentral.net"         = "dicebubble2024.concentral.net"
    "dicebubble5.concentral.net"        = "dicebubble2016.concentral.net"
    "maxicon.concentral.net"            = "maxicon2026.concentral.net"
    "molw.concentral.net"               = "molw2017.concentral.net"
    "rpitheorycon.concentral.net"       = "rpitheorycon2020.concentral.net"
    "spacebubble.concentral.net"        = "virtualspacebubble2023.concentral.net"
    "summerlarpin.concentral.net"       = "summerlarpin2027.concentral.net"
    "summerlarping.concentral.net"      = "summerlarpin2027.concentral.net"
    "tabercreek.concentral.net"         = "tabercreek-2027.concentral.net"
    "tapestries2025.concentral.net"     = "2025.tapestrieslarp.org"
    "timebubble.concentral.net"         = "timebubble2026.concentral.net"
    "virtualspacebubble.concentral.net" = "virtualspacebubble2023.concentral.net"
    "vsb.concentral.net"                = "virtualspacebubble2023.concentral.net"
    "vsb2020.concentral.net"            = "virtualspacebubble2020.concentral.net"
    "writersblock.concentral.net"       = "writersblock2024.concentral.net"
  }

  concentral_net_convention_mx_subdomains = toset([
    "alarpfestival-2024",
    "alarpfestival-2025",
    "alarpfestival-2027",
    "cyberol2020",
    "hrsfanssummerparty-2020",
    "hrsfanssummerparty-2021",
    "jennylarps",
    "summerlarpin2020",
    "summerlarpin2021",
    "summerlarpin2022",
    "summerlarpin2023",
    "tidalpull2023",
    "tidalpull2025"
  ])
}

resource "cloudflare_zone" "concentral_net" {
  account = {
    id = "9e36b5cabcd5529d3bd08131b7541c06"
  }
  name = "concentral.net"
}

resource "cloudflare_zone_setting" "concentral_net_ssl" {
  zone_id    = cloudflare_zone.concentral_net.id
  setting_id = "ssl"
  value      = "flexible"
}

resource "cloudflare_zone_setting" "concentral_net_always_use_https" {
  zone_id    = cloudflare_zone.concentral_net.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "concentral_net_security_header" {
  zone_id    = cloudflare_zone.concentral_net.id
  setting_id = "security_header"
  value = [{
    enabled            = true
    include_subdomains = true
    preload            = true
    max_age            = 31536000
  }]
}

module "concentral_net_apex_redirect" {
  for_each = local.concentral_net_redirects

  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_apex_redirect?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id                       = cloudflare_zone.concentral_net.id
  domain_name                   = each.key
  redirect_destination_hostname = each.value
  redirect_destination_protocol = "https"
  alternative_names             = []
}

resource "cloudflare_dns_record" "concentral_net_cname" {
  for_each = local.concentral_net_cnames

  zone_id = cloudflare_zone.concentral_net.id
  name    = "${each.key}.concentral.net"
  type    = "CNAME"
  content = trimsuffix(each.value, ".")
  ttl     = 1
}

module "concentral_net_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id           = cloudflare_zone.concentral_net.id
  name              = "concentral.net"
  verification_code = module.forwardemail_receiving.verification_records_by_domain["concentral.net"]
}

module "concentral_net_convention_mx_forwardemail_receiving_domain" {
  for_each = setintersection(
    keys(module.forwardemail_receiving.verification_records_by_domain),
    [for subdomain in local.concentral_net_convention_mx_subdomains : "${subdomain}.concentral.net"]
  )
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id           = cloudflare_zone.concentral_net.id
  name              = each.value
  verification_code = module.forwardemail_receiving.verification_records_by_domain[each.value]
}

module "concentral_net_convention_mx_events_forwardemail_receiving_domain" {
  for_each = setintersection(
    keys(module.forwardemail_receiving.verification_records_by_domain),
    [for subdomain in local.concentral_net_convention_mx_subdomains : "events.${subdomain}.concentral.net"]
  )
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id           = cloudflare_zone.concentral_net.id
  name              = each.value
  verification_code = module.forwardemail_receiving.verification_records_by_domain[each.value]
}

# Having an MX record breaks the wildcard CNAME, so we have to have a specific A record for each MX domain
# Served from the AWS load balancer through Cloudflare's proxy. A proxied CNAME can sit beside the MX records, since
# resolvers only ever see Cloudflare's addresses.
resource "cloudflare_dns_record" "concentral_net_convention_subdomain_aws" {
  for_each = local.concentral_net_convention_mx_subdomains

  zone_id = cloudflare_zone.concentral_net.id
  name    = "${each.value}.concentral.net"
  type    = "CNAME"
  content = aws_lb.neil_production.dns_name
  proxied = true
  ttl     = 1
}

# The zone stays "flexible"; this overrides that for the hosts served from AWS.
resource "cloudflare_ruleset" "concentral_net_config" {
  zone_id = cloudflare_zone.concentral_net.id
  name    = "default"
  kind    = "zone"
  phase   = "http_config_settings"

  rules = [{
    description       = "Full (strict) TLS to the AWS load balancer"
    expression        = "http.host in {${join(" ", [for subdomain in sort(local.concentral_net_convention_mx_subdomains) : "\"${subdomain}.concentral.net\""])}}"
    action            = "set_config"
    action_parameters = { ssl = "strict" }
    enabled           = true
  }]
}

