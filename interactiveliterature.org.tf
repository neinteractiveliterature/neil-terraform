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

  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudflare_apex_redirect?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id                       = cloudflare_zone.interactiveliterature_org.id
  domain_name                   = each.key
  redirect_destination_hostname = each.value
  redirect_destination_protocol = "https"
  alternative_names             = []
}

module "interactiveliterature_org_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = "interactiveliterature.org"
  verification_code = module.forwardemail_receiving.verification_records_by_domain["interactiveliterature.org"]
}

resource "cloudflare_dns_record" "interactiveliterature_org_acme_challenge_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "_acme-challenge.interactiveliterature.org"
  type    = "CNAME"
  content = "interactiveliterature.org.j2o5oe.flydns.net"
  ttl     = 1
}

# Served from the AWS load balancer through Cloudflare's proxy. A proxied CNAME can sit beside the MX records, since
# resolvers only ever see Cloudflare's addresses.
resource "cloudflare_dns_record" "interactiveliterature_org_convention_subdomain_aws" {
  for_each = local.interactiveliterature_org_intercode_subdomains

  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "${each.value}.interactiveliterature.org"
  type    = "CNAME"
  content = aws_lb.neil_production.dns_name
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
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"
  for_each = setintersection(
    keys(module.forwardemail_receiving.verification_records_by_domain),
    [for subdomain in local.interactiveliterature_org_intercode_subdomains : "${subdomain}.interactiveliterature.org"]
  )

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = each.value
  verification_code = module.forwardemail_receiving.verification_records_by_domain[each.value]
}

module "interactiveliterature_org_convention_subdomain_events_forwardemail_receiving_domain" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//forwardemail_receiving_domain?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"
  for_each = setintersection(
    keys(module.forwardemail_receiving.verification_records_by_domain),
    [for subdomain in local.interactiveliterature_org_intercode_subdomains : "${subdomain}.events.interactiveliterature.org"]
  )

  zone_id           = cloudflare_zone.interactiveliterature_org.id
  name              = "events.${each.value}"
  verification_code = module.forwardemail_receiving.verification_records_by_domain[each.value]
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
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudfront_with_acm?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  domain_name              = "old.interactiveliterature.org"
  origin_id                = "interactiveliterature-org-s3"
  origin_domain_name       = aws_s3_bucket_website_configuration.www_interactiveliterature_org.website_endpoint
  origin_protocol_policy   = "http-only"
  add_security_headers_arn = aws_lambda_function.addSecurityHeaders.qualified_arn
  zone_id                  = cloudflare_zone.interactiveliterature_org.id
  compress                 = true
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

resource "cloudflare_dns_record" "interactiveliterature_org_intercode_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "intercode.interactiveliterature.org"
  type    = "CNAME"
  content = "neinteractiveliterature.github.io"
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_listmonk_cname" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "listmonk.interactiveliterature.org"
  type    = "CNAME"
  content = local.listmonk_on_ecs ? aws_lb.neil_production.dns_name : "neil-listmonk.fly.dev"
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
  content = aws_lb.neil_production.dns_name
  ttl     = 1
}

resource "cloudflare_dns_record" "interactiveliterature_org_vector" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "vector.interactiveliterature.org"
  type    = "CNAME"
  content = "neil-vector.fly.dev"
  ttl     = 1
}


resource "cloudflare_dns_record" "interactiveliterature_org_vector_acme_challenge" {
  zone_id = cloudflare_zone.interactiveliterature_org.id
  name    = "_acme-challenge.vector.interactiveliterature.org"
  type    = "CNAME"
  content = "vector.interactiveliterature.org.yzrggx.flydns.net"
  ttl     = 1
}

resource "github_repository" "www_interactiveliterature_org" {
  name         = "www.interactiveliterature.org"
  description  = "The web site for NEIL"
  has_issues   = true
  has_projects = true
  has_wiki     = false
}

resource "github_repository_vulnerability_alerts" "www_interactiveliterature_org" {
  repository = github_repository.www_interactiveliterature_org.name
}

module "www_interactiveliterature_org_sst_github_deployment" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//sst_github_deployment?ref=78c6946f465e0053374fd0fca834ea2e02b48b95"

  app_name              = "neil-website"
  cloudflare_account_id = cloudflare_account.neil.id
  github_repository = {
    name      = github_repository.www_interactiveliterature_org.name
    full_name = github_repository.www_interactiveliterature_org.full_name
  }
  oidc_provider_arn         = module.github-oidc.oidc_provider_arn
  writable_cloudflare_zones = [cloudflare_zone.interactiveliterature_org.id]
}

# The website limits its server function's concurrency, which the module's policy doesn't allow. The function's name is
# truncated to "neil-websit-…".
resource "aws_iam_role_policy" "www_interactiveliterature_org_deploy_concurrency" {
  name = "function-concurrency"
  role = reverse(split("/", module.www_interactiveliterature_org_sst_github_deployment.aws_deploy_oidc_role))[0]

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ManageFunctionConcurrency"
        Effect = "Allow"
        Action = [
          "lambda:PutFunctionConcurrency",
          "lambda:DeleteFunctionConcurrency",
        ]
        Resource = "arn:aws:lambda:us-east-1:${data.aws_caller_identity.current.account_id}:function:neil-websit*"
      },
    ]
  })
}

output "www_interactiveliterature_org_smtp_url" {
  sensitive = true
  value     = module.www_interactiveliterature_org_sst_github_deployment.smtp_url
}

# The website's database role. It predates Terraform management (only its
# database is imported in databases.tf), so import it and take over just the
# password, like intercode_production does. The password is also an SST secret
# on the website (DATABASE_URL); Terraform cannot write that, so after changing
# it here set the secret from the output below and redeploy the site.
resource "random_password" "www_interactiveliterature_org_production_db" {
  length  = 32
  special = false
}

import {
  to = postgresql_role.www_interactiveliterature_org_production
  id = "www_interactiveliterature_org_production"
}

resource "postgresql_role" "www_interactiveliterature_org_production" {
  name     = "www_interactiveliterature_org_production"
  login    = true
  password = random_password.www_interactiveliterature_org_production_db.result

  # Only take over login/password; leave every other already-set attribute
  # exactly as it is so import can't reset something on the live role.
  lifecycle {
    ignore_changes = [
      superuser,
      create_database,
      create_role,
      replication,
      bypass_row_level_security,
      inherit,
      connection_limit,
      search_path,
      valid_until,
      statement_timeout,
      roles,
      skip_reassign_owned,
      skip_drop_role,
    ]
  }
}

# The value for the website's DATABASE_URL SST secret, in the format the app
# expects (the RDS CA bundle ships with the migrator in drizzle/).
output "www_interactiveliterature_org_production_database_url" {
  sensitive = true
  value     = "postgres://${postgresql_role.www_interactiveliterature_org_production.name}:${random_password.www_interactiveliterature_org_production_db.result}@${aws_db_instance.neil_production.endpoint}/${postgresql_database.production["www_interactiveliterature_org_production"].name}?sslrootcert=drizzle/rds-global-bundle.pem"
}
