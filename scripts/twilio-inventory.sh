#!/usr/bin/env bash
# Lists the Twilio phone numbers and Messaging Services, for importing into
# OpenTofu. Read-only. Prints no credentials, and strips query strings and
# userinfo from webhook URLs in case they carry tokens.
#
# Usage: AWS_PROFILE=neil scripts/twilio-inventory.sh
set -euo pipefail

param() {
  aws ssm get-parameter --region us-east-1 --with-decryption \
    --name "/neil-terraform/neil_terraform_twilio_$1" --query Parameter.Value --output text ||
    { echo "Could not read SSM parameter /neil-terraform/neil_terraform_twilio_" >&2; return 1; }
}

account_sid=$(param account_sid)
key_sid=$(param api_key_sid)
key_secret=$(param api_key_secret)

# Credentials go to curl on stdin so they don't show up in the process list
get() {
  printf 'user = "%s:%s"\n' "$key_sid" "$key_secret" | curl --silent --show-error --fail --config - "$1"
}

# shellcheck disable=SC2016
clean='def clean: if . == null or . == "" then null else sub("[?#].*$"; "") | sub("://[^/@]*@"; "://") end;'

numbers=$(get "https://api.twilio.com/2010-04-01/Accounts/$account_sid/IncomingPhoneNumbers.json?PageSize=1000" |
  jq "$clean"'
    if .next_page_uri then error("more than one page of phone numbers") else . end
    | [.incoming_phone_numbers[] | {
        sid, phone_number, friendly_name,
        voice_url: (.voice_url | clean),
        sms_url: (.sms_url | clean),
        status_callback: (.status_callback | clean)
      }]')

service_list=$(get "https://messaging.twilio.com/v1/Services?PageSize=100" |
  jq -c 'if .meta.next_page_url then error("more than one page of Messaging Services") else . end | .services[]')

services='[]'
while IFS= read -r service; do
  [ -n "$service" ] || continue
  sid=$(jq -r .sid <<<"$service")
  members=$(get "https://messaging.twilio.com/v1/Services/$sid/PhoneNumbers?PageSize=100" |
    jq 'if .meta.next_page_url then error("more than one page of numbers in a service") else . end
        | [.phone_numbers[].sid]')
  services=$(jq --argjson service "$service" --argjson members "$members" "$clean"'
    . + [$service | {
      sid, friendly_name,
      inbound_request_url: (.inbound_request_url | clean),
      status_callback: (.status_callback | clean),
      phone_number_sids: $members
    }]' <<<"$services")
done <<<"$service_list"

jq -n --argjson phone_numbers "$numbers" --argjson messaging_services "$services" \
  '{$phone_numbers, $messaging_services}'
