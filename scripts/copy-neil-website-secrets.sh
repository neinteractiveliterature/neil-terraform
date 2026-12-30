#!/usr/bin/env bash
# Copies the NEIL website's production secrets that are issued elsewhere from SST to where OpenTofu reads its own
# (/neil-terraform/*, see state.tf), without displaying them. Run once, before the first apply.
#
#   scripts/copy-neil-website-secrets.sh [app checkout]
set -euo pipefail

infra=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-$infra/../www.interactiveliterature.org}
export AWS_PROFILE=${AWS_PROFILE:-neil}

list=$(cd "$app" && yarn sst secret list --stage production) || { echo "Could not list SST secrets" >&2; exit 1; }

for name in AKISMET_API_KEY GITHUB_OAUTH_SECRET; do
  # A stage's own value is listed after any fallback, so the last one wins
  secret=$(printf '%s\n' "$list" | grep "^$name=" | tail -1 | cut -d= -f2-)
  [ -n "$secret" ] || { echo "No $name found" >&2; exit 1; }

  parameter=/neil-terraform/neil_website_$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')
  # Read from stdin, to keep the value out of the process list
  printf '%s' "$secret" | aws ssm put-parameter --region us-east-1 --type SecureString --name "$parameter" \
    --value file:///dev/stdin >/dev/null
  echo "Copied $name to $parameter"
done
