locals {
  unmanaged_sending_domains = toset([
    "aegames.org",
    "beconlarp.com",
    "festivalofthelarps.com",
    "greaterbostonlarpsociety.org",
    "natbudin.com",
    "tapestrieslarp.org"
  ])

  managed_sending_domains = {
    "concentral.net"            = module.managed_domains.concentral_net.id
    "extraconlarp.org"          = module.managed_domains.extraconlarp_org.id
    "interactiveliterature.org" = module.managed_domains.interactiveliterature_org.id
    "interconlarp.org"          = module.managed_domains.interconlarp_org.id
    "larplibrary.org"           = module.managed_domains.larplibrary_org.id
    "neilhosting.net"           = module.managed_domains.neilhosting_net.id
  }
}

resource "aws_ses_domain_identity" "unmanaged_domain" {
  for_each = local.unmanaged_sending_domains

  domain = each.value
}

resource "aws_ses_domain_dkim" "unmanaged_domain" {
  for_each = local.unmanaged_sending_domains

  domain = aws_ses_domain_identity.unmanaged_domain[each.value].domain
}

module "managed_ses_sending_domain" {
  for_each = local.managed_sending_domains

  source      = "github.com/neinteractiveliterature/neil-terraform-modules//ses_sending_domain?ref=${local.neil_modules_ref}"
  zone_id     = each.value
  domain_name = each.key
}
