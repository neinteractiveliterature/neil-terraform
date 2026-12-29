#!/usr/bin/env bash
# Copies Larp Library's production BETTER_AUTH_SECRET from SST into OpenTofu's state, as version 1, without displaying
# it (see modules/larp_library). Run once, before the first apply.
#
#   scripts/import-larp-library-better-auth-secret.sh [app checkout]
set -euo pipefail

infra=$(cd "$(dirname "$0")/.." && pwd)
app=${1:-$infra/../larp_library}
export AWS_PROFILE=${AWS_PROFILE:-neil}

list=$(cd "$app" && yarn sst secret list --stage production) || { echo "Could not list SST secrets" >&2; exit 1; }
# A stage's own value is listed after any fallback, so the last one wins
secret=$(printf '%s\n' "$list" | grep '^BETTER_AUTH_SECRET=' | tail -1 | cut -d= -f2-)
[ -n "$secret" ] || { echo "No BETTER_AUTH_SECRET found" >&2; exit 1; }
case $secret in
  *,* | \{*) echo "The secret holds more than one version, so it can't be imported as it is" >&2; exit 1 ;;
esac

# The import prints the value, so discard all of its output
if tofu -chdir="$infra" import 'module.larp_library_production.module.larp_library_better_auth_secret.random_password.this["1"]' "$secret" >/dev/null 2>&1; then
  echo "Imported the secret. tofu plan must not create a password in module.larp_library_production.module.larp_library_better_auth_secret."
else
  echo "Import failed. Are the other secrets copied, are you signed in to AWS, and is it not already imported?" >&2
  exit 1
fi
