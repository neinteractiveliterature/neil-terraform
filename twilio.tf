# Twilio phone numbers and Messaging Services, via a community provider
# (RJPearson94/twilio, pinned in main.tf). API keys are deliberately created by
# hand, and apps should read Twilio values from SSM rather than directly from
# these resources, so that the provider stays easy to remove.
#
# Destroying a phone number resource can release the number, so every one of
# them needs `lifecycle { prevent_destroy = true }`.
provider "twilio" {
  account_sid = local.secrets["neil_terraform_twilio_account_sid"]
  api_key     = local.secrets["neil_terraform_twilio_api_key_sid"]
  api_secret  = local.secrets["neil_terraform_twilio_api_key_secret"]
}
