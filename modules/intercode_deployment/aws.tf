module "intercode_aws_resources" {
  source = "https://github.com/neinteractiveliterature/intercode/archive/${var.intercode_ref}.tar.gz//intercode-${var.intercode_ref}/terraform/modules/intercode_aws_resources"

  name                     = var.name
  s3_bucket_name           = var.uploads.bucket_name
  alarm_email_destinations = var.alarm_email_destinations
  database_url             = terraform_data.intercode_production_database_url.output
  default_currency         = "USD"
  ses_configuration_set    = var.ses_configuration_set

  stripe = var.stripe != null ? {
    secret_key              = var.stripe.secret_key
    publishable_key         = var.stripe.publishable_key
    connect_endpoint_secret = stripe_webhook_endpoint.intercode_connect[0].secret
  } : null

  turnstile = var.turnstile != null ? {
    secret_key = cloudflare_turnstile_widget.intercode[0].secret
    site_key   = cloudflare_turnstile_widget.intercode[0].sitekey
  } : null

  twilio = var.twilio != null ? {
    account_sid = var.twilio.account_sid
    auth_token  = var.twilio.auth_token
    sms_number  = var.twilio.sms_number
  } : null

  assets_host          = var.assets.host
  uploads_host         = "https://${var.uploads.domain_name}"
  cloudwatch_log_group = var.cloudwatch_log_group
  intercode_host       = var.intercode_host

  autoscale = {
    min_instances = 2
    max_instances = 10
  }
}
