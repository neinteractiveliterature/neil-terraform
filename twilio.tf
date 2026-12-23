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

locals {
  # Only an identifier, but SSM values are all marked sensitive, which import
  # block IDs can't be
  twilio_account_sid = nonsensitive(local.secrets["neil_terraform_twilio_account_sid"])

  twilio_phone_number_sids = {
    neil_010 = "PN7c8f4b2b092a1405514ca82f3509f557"
    safety   = "PNf4bd6040bd3daa5ef13ec2de7109cbc5"
  }
}

# This repo is public, so the numbers themselves, and the TwiML Bin URL, are
# looked up from Twilio rather than written here
data "twilio_phone_number" "existing" {
  for_each = local.twilio_phone_number_sids

  account_sid = local.twilio_account_sid
  sid         = each.value
}

# (415) NEIL-010, handled by a TwiML Bin in the Twilio console
resource "twilio_phone_number" "neil_010" {
  account_sid   = local.twilio_account_sid
  phone_number  = data.twilio_phone_number.existing["neil_010"].phone_number
  friendly_name = "(415) NEIL-010"

  emergency_address_sid = data.twilio_phone_number.existing["neil_010"].emergency_address_sid

  voice {
    url = data.twilio_phone_number.existing["neil_010"].voice[0].url
  }

  messaging {
    url = data.twilio_phone_number.existing["neil_010"].messaging[0].url
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Safety line, handled by Rotator
resource "twilio_phone_number" "safety" {
  account_sid   = local.twilio_account_sid
  phone_number  = data.twilio_phone_number.existing["safety"].phone_number
  friendly_name = "(313) SAFETY-4"

  emergency_address_sid = data.twilio_phone_number.existing["safety"].emergency_address_sid

  voice {
    url = "https://rotator.interactiveliterature.org/webhooks/incoming"
  }

  messaging {
    url = "https://rotator.interactiveliterature.org/webhooks/text"
  }

  lifecycle {
    prevent_destroy = true
  }
}

# Deleting the service would take any A2P campaign registered to it along
resource "twilio_messaging_service" "charity" {
  friendly_name = "Charity"

  # Keeps each number's own webhooks in charge of incoming messages
  use_inbound_webhook_on_number = true

  lifecycle {
    prevent_destroy = true
  }
}

resource "twilio_messaging_phone_number" "charity" {
  for_each = local.twilio_phone_number_sids

  service_sid = twilio_messaging_service.charity.sid
  sid         = each.value

  lifecycle {
    prevent_destroy = true
  }
}

import {
  to = twilio_phone_number.neil_010
  id = "/Accounts/${local.twilio_account_sid}/PhoneNumbers/${local.twilio_phone_number_sids["neil_010"]}"
}

import {
  to = twilio_phone_number.safety
  id = "/Accounts/${local.twilio_account_sid}/PhoneNumbers/${local.twilio_phone_number_sids["safety"]}"
}

import {
  to = twilio_messaging_service.charity
  id = "/Services/MG5ad581adb8fa605b8b70f9dc54f65a69"
}

import {
  for_each = local.twilio_phone_number_sids

  to = twilio_messaging_phone_number.charity[each.key]
  id = "/Services/MG5ad581adb8fa605b8b70f9dc54f65a69/PhoneNumbers/${each.value}"
}
