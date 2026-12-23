module "forwardemail_receiving" {
  source     = "https://github.com/neinteractiveliterature/intercode/archive/${local.intercode_ref}.tar.gz//intercode-${local.intercode_ref}/terraform/modules/forwardemail_receiving"
  api_key    = local.secrets["forwardemail_api_key"]
  page_count = 2
  ssm_name   = "intercode_production"
}
