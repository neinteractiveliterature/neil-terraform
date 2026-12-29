# Keeps previous Intercode releases' built assets available after each deploy (neinteractiveliterature/intercode#12232).
# Each release uploads its assets here and marks the files it dropped as obsolete; they expire 30 days later.
#
# var.assets_host (module.intercode_assets_cloudfront) is served from this bucket, through the bucket's
# origin access control. Its distribution has to be listed in cloudfront_distribution_arns below, so that it can read
# the bucket, and needs a root object that doesn't exist (otherwise "/" is a listing of the bucket) and the CORS
# response headers policy at the end of this file.

module "intercode_assets_bucket" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${var.intercode_ref}.tar.gz//intercode-${var.intercode_ref}/terraform/modules/assets_bucket_intercode"

  bucket_name    = var.assets_bucket_name
  retention_days = 30

  cloudfront_distribution_arns = [module.intercode_assets_cloudfront.cloudfront_distribution.arn]

  # Reuse the account's existing GitHub Actions OIDC provider (it can only have one).
  github_repository        = var.github_repo_full_name
  github_oidc_provider_arn = var.github_oidc_provider_arn

  # Release tags (what the release workflow runs on), and main, so that the "Upload assets to bucket" workflow can be
  # run by hand to upload an already-built commit. Giving a value here replaces the module's default of tags only.
  github_oidc_subjects = [
    "repo:${var.github_repo_full_name}:ref:refs/tags/*",
    "repo:${var.github_repo_full_name}:ref:refs/heads/main",
  ]
}

module "intercode_assets_cloudfront" {
  source = "github.com/neinteractiveliterature/neil-terraform-modules//cloudfront_with_acm?ref=${var.neil_modules_ref}"

  domain_name = var.assets_host
  origin_id   = "intercode"

  origin_domain_name         = module.intercode_assets_bucket.bucket_regional_domain_name
  origin_access_control_id   = module.intercode_assets_bucket.origin_access_control_id
  origin_request_policy_id   = "88a5eaf4-2fd4-4709-b370-b4c650ea3fcf" # Managed-CORS-S3Origin
  response_headers_policy_id = aws_cloudfront_response_headers_policy.intercode_assets_cors.id

  # CloudFront can list the bucket (so that a missing file is a 404, not a 403), and a request for the bucket root is a
  # listing. A root object that doesn't exist makes "/" a 404 instead.
  default_root_object = "index.html"

  add_security_headers_arn = var.add_security_headers_arn
  zone_id                  = var.assets_cloudflare_zone_id
  compress                 = true
}

resource "cloudflare_dns_record" "assets" {
  zone_id = var.assets_cloudflare_zone_id
  name    = var.assets_host
  type    = "CNAME"
  content = module.intercode_assets_cloudfront.cloudfront_distribution.domain_name
  ttl     = 1
}

# These two repository variables turn on the release workflow's upload to the bucket (its assets-bucket-release job is
# skipped while ASSETS_BUCKET is unset), so applying them starts uploads with the next intercode release. Delete
# ASSETS_BUCKET to turn the uploads off.
resource "github_actions_variable" "intercode_assets_bucket" {
  count = var.github_variables_enabled ? 1 : 0

  repository    = var.github_repo_name
  variable_name = "ASSETS_BUCKET"
  value         = module.intercode_assets_bucket.bucket_name
}

resource "github_actions_variable" "intercode_assets_upload_role_arn" {
  count = var.github_variables_enabled ? 1 : 0

  repository    = var.github_repo_name
  variable_name = "ASSETS_UPLOAD_ROLE_ARN"
  value         = module.intercode_assets_bucket.release_upload_role_arn
}

# The release workflow's assets-bucket-release job bakes this host into the uploaded files (script/substituteAssetsHost.sh),
# and fails when it is unset. It must match the ASSETS_HOST
# setting that the app gets (aws.tf).
resource "github_actions_variable" "intercode_assets_host" {
  count = var.github_variables_enabled ? 1 : 0

  repository    = var.github_repo_name
  variable_name = "ASSETS_HOST"
  value         = var.assets_host
}

# CORS for the assets distribution. CloudFront adds the header on every response, cache hits included, whereas the
# bucket's own CORS configuration only answers requests that carry an Origin header, and the distribution caches without
# Origin in the key, so a hit on an object first cached without one would have no CORS header. Sending it for every
# origin and method matches what Rails and the assets nginx did before.
resource "aws_cloudfront_response_headers_policy" "intercode_assets_cors" {
  name    = "${var.name}-assets-cors"
  comment = "Always allow cross-origin GET/HEAD of Intercode assets, as Rails and the assets nginx do"

  cors_config {
    access_control_allow_credentials = false
    origin_override                  = true

    access_control_allow_headers {
      items = ["*"]
    }

    access_control_allow_methods {
      items = ["GET", "HEAD"]
    }

    access_control_allow_origins {
      items = ["*"]
    }
  }
}
