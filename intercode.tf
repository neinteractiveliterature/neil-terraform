locals {
  intercode_domains = toset([
    "*.beconlarp.com",
    "*.neilhosting.net",
    "thepitch.aegames.org",
    "*.demo.concentral.net",
    "*.gbls.concentral.net",
    "*.festivalofthelarps.com",
    "*.extraconlarp.org",
    "neilhosting.net",
    "www.neilhosting.net",
    "5pi-con.natbudin.com",
    "*.concentral.net",
    "*.interactiveliterature.org",
    "signups.greaterbostonlarpsociety.org",
    "*.interconlarp.org"
  ])

  # Auth (sign-up included) now happens on a single OIDC issuer host
  # regardless of which convention domain the user started on -- other
  # domains never actually render the Turnstile widget, so they don't need
  # to be here. (A Turnstile widget can only have 10 domains anyway; the
  # full intercode_domains list has more than that.)
  intercode_turnstile_domains = toset(["neilhosting.net", "www.neilhosting.net"])
}



module "intercode_sentry" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${local.intercode_ref}.tar.gz//intercode-${local.intercode_ref}/terraform/modules/sentry"

  ssm_name             = "intercode_production"
  organization         = sentry_organization.neil.slug
  project              = sentry_project.intercode.slug
  release_token        = local.secrets["intercode_sentry_release_token"]
  traces_sample_rate   = "1.0"
  profiles_sample_rate = "1.0"
}

resource "github_repository" "intercode" {
  name        = "intercode"
  description = "The future of convention web applications"

  allow_auto_merge       = true
  delete_branch_on_merge = true
  has_issues             = true
  has_projects           = true
  has_wiki               = true

  lifecycle {
    ignore_changes = [pages]
  }
}

resource "github_repository_pages" "intercode" {
  repository = github_repository.intercode.name
  build_type = "legacy"
  cname      = cloudflare_dns_record.interactiveliterature_org_intercode_cname.name

  source {
    branch = "gh-pages"
    path   = "/"
  }
}

resource "github_repository_vulnerability_alerts" "intercode" {
  repository = github_repository.intercode.name
}

resource "sentry_project" "intercode" {
  organization = sentry_organization.neil.slug

  teams    = [sentry_team.neil.slug]
  name     = "intercode"
  slug     = "intercode"
  platform = "ruby-rails"
}

data "sentry_organization_integration" "slack" {
  organization = sentry_organization.neil.slug
  provider_key = "slack"
  name         = "NEIL" # update to match your Slack workspace name in Sentry
}

module "intercode_production" {
  source = "./modules/intercode_deployment"

  name                      = "intercode_production"
  intercode_host            = "www.neilhosting.net"
  intercode_ref             = local.intercode_ref
  neil_modules_ref          = local.neil_modules_ref
  assets_cloudflare_zone_id = cloudflare_zone.neilhosting_net.id
  github_oidc_provider_arn  = module.github-oidc.oidc_provider_arn
  assets_bucket_name        = "intercode2-production-assets"
  assets_host               = "assets.neilhosting.net"
  github_repo_name          = github_repository.intercode.name
  github_repo_full_name     = github_repository.intercode.full_name
  github_variables_enabled  = true
  iam_name_prefix           = "intercode-ecs"
  vpc_id                    = module.shared_infrastructure.vpc_id
  cluster_id                = module.shared_infrastructure.production_ecs_cluster_id
  cluster_name              = module.shared_infrastructure.production_ecs_cluster_name
  capacity_provider_name    = module.shared_infrastructure.ecs_capacity_provider_name
  ssm_path                  = "/intercode_production"
  db_name                   = "intercode_production"
  db_user                   = "intercode_production"
  cloudwatch_log_group      = "intercode2_production"
  db_resource_id            = module.shared_infrastructure.production_db_resource_id
  db_endpoint               = module.shared_infrastructure.production_db_endpoint
  cloudflare_account_id     = cloudflare_account.neil.id
  turnstile_domains         = toset(["neilhosting.net", "www.neilhosting.net"])
  add_security_headers_arn  = aws_lambda_function.addSecurityHeaders.qualified_arn
  alarm_email_destinations = toset([
    "natbudin@gmail.com"
  ])
  ses_configuration_set = module.intercode_ses_email_receiving.configuration_set_name

  # Lets the app's autoscaler set how many tasks each service runs
  autoscaling = true

  # Task counts the services are created with. Changing these doesn't affect existing services, since the autoscaler
  # owns their counts; use "aws ecs update-service --desired-count" instead.
  web_count    = 2
  worker_count = 1

  # Tasks read their SSM parameters when they start, so replace them when a module changes one
  triggers = {
    sentry_version       = module.intercode_sentry.ssm_parameters_version
    forwardemail_version = module.forwardemail_receiving.ssm_parameters_version
  }

  ecs = {
    cluster_arn  = module.shared_infrastructure.production_ecs_cluster_arn
    cluster_name = module.shared_infrastructure.production_ecs_cluster_name
  }

  uploads = {
    bucket_name        = "intercode2-production"
    domain_name        = "uploads.neilhosting.net"
    cloudflare_zone_id = cloudflare_zone.neilhosting_net.id
  }

  twilio = {
    account_sid = local.secrets["intercode_twilio_account_sid"]
    auth_token  = local.secrets["intercode_twilio_auth_token"]
    sms_number  = module.shared_infrastructure.neil_010_phone_number
  }

  stripe = {
    publishable_key = local.secrets["intercode_stripe_publishable_key"]
    secret_key      = local.secrets["intercode_stripe_secret_key"]
  }

  ingress = {
    load_balancer = {
      arn        = module.shared_infrastructure.production_lb_arn
      arn_suffix = module.shared_infrastructure.production_lb_arn_suffix
    }

    # Zones in our Cloudflare account, which Terraform can validate by itself. The first name is the certificate's main one.
    managed_certificates = {
      "neilhosting.net" = {
        zone_id = cloudflare_zone.neilhosting_net.id
        names   = ["*.neilhosting.net", "neilhosting.net"]
      }
      "concentral.net" = {
        zone_id = cloudflare_zone.concentral_net.id
        names   = ["*.concentral.net", "*.demo.concentral.net", "*.gbls.concentral.net"]
      }
      "extraconlarp.org" = {
        zone_id = cloudflare_zone.extraconlarp_org.id
        names   = ["*.extraconlarp.org"]
      }
      "interconlarp.org" = {
        zone_id = cloudflare_zone.interconlarp_org.id
        names   = ["*.interconlarp.org"]
      }
      "interactiveliterature.org" = {
        zone_id = cloudflare_zone.interactiveliterature_org.id
        names   = ["*.interactiveliterature.org"]
      }
      "occultopus.org" = {
        zone_id = cloudflare_zone.occultopus_org.id
        names   = ["*.occultopus.org"]
      }
    }

    # DNS for these is elsewhere, so someone has to add each one's validation record by hand (see the output below)
    external_certificates = toset([
      "*.beconlarp.com",
      "*.festivalofthelarps.com",
      "*.tapestrieslarp.org",
      "thepitch.aegames.org",
      "5pi-con.natbudin.com",
      "signups.greaterbostonlarpsociety.org",
    ])

    # Add a name here once its certificate has been issued, to have the load balancer serve it
    external_certificates_issued = toset([
      "*.beconlarp.com",
      "*.festivalofthelarps.com",
      "*.tapestrieslarp.org",
      "thepitch.aegames.org",
      "5pi-con.natbudin.com",
      "signups.greaterbostonlarpsociety.org",
    ])

    # ACM asks for the same record every time this account requests a certificate for a domain. The interconlarp.org
    # CloudFront certificate (module.interconlarp_org_cloudfront) already publishes this one for the apex, and Cloudflare
    # won't take a second copy. If that module goes, stop excluding it here, or the certificate won't renew.
    validation_records_published_elsewhere = toset(["*.interconlarp.org"])
  }
}

module "intercode_ses_email_receiving" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${local.intercode_ref}.tar.gz//intercode-${local.intercode_ref}/terraform/modules/ses_email_receiving"

  name                      = "intercode"
  inbox_bucket_name         = "intercode-inbox"
  sns_notification_endpoint = "https://www.neilhosting.net/sns_notifications"
  iam_group_name            = module.intercode_production.iam_group_name
}
