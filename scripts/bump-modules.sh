#!/usr/bin/env bash
# Pins every NEIL module source to the latest commit on its repository's main branch.
# Afterwards: tofu init, review git diff, then tofu plan.
set -euo pipefail

cd "$(dirname "$0")/.."

for repo in neil-terraform-modules intercode; do
  sha=$(git ls-remote "https://github.com/neinteractiveliterature/$repo" refs/heads/main | cut -f1)
  if [ -z "$sha" ]; then
    echo "Couldn't find main in $repo" >&2
    exit 1
  fi

  # Replaces the whole query string: depth=1 can't be combined with a commit hash.
  REPO=$repo SHA=$sha perl -pi -e \
    's{(github\.com/neinteractiveliterature/\Q$ENV{REPO}\E(?:\.git)?//[^"?]*\?ref=)[^"]*}{$1$ENV{SHA}}g' ./*.tf

  echo "$repo: $sha"
  echo "  https://github.com/neinteractiveliterature/$repo/commits/$sha"
done
