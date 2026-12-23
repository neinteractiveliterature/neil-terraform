#!/usr/bin/env bash
# Pins NEIL module sources to the latest commit on each repository's main branch, by rewriting module_versions.tf.
# Afterwards: tofu init, review git diff, then tofu plan.
set -euo pipefail

cd "$(dirname "$0")/.."

bump() {
  local repo=$1 name=$2 sha
  sha=$(git ls-remote "https://github.com/neinteractiveliterature/$repo" refs/heads/main | cut -f1)
  if [ -z "$sha" ]; then
    echo "Couldn't find main in $repo" >&2
    exit 1
  fi

  NAME=$name SHA=$sha perl -pi -e 's{^(\s*\Q$ENV{NAME}\E\s*=\s*)"[^"]*"}{$1"$ENV{SHA}"}' module_versions.tf

  echo "$repo: $sha"
  echo "  https://github.com/neinteractiveliterature/$repo/commits/$sha"
}

bump neil-terraform-modules neil_modules_ref
bump intercode intercode_ref
