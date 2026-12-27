#!/usr/bin/env bash
# Shows the diff of a pull request whose plan is waiting for approval, then approves that run if you say so.
# Usage: scripts/approve-plan.sh [PR number]    (defaults to the current branch's pull request)
#
# Approving lets the branch's code use the plan role and tokens (ci_plan.tf), so read the diff.
set -euo pipefail

cd "$(dirname "$0")/.."

# Colors a diff, and shows control characters (^[ for escape) so that the branch can't use them to hide or rewrite lines
show_diff() {
  COLOR=$([ -t 1 ] && [ -z "${NO_COLOR-}" ] && echo 1 || true) perl -CSD -ne '
    chomp;
    s/([\x00-\x08\x0b-\x1f\x7f])/"^" . chr(ord($1) ^ 64)/ge;
    s/([\x{80}-\x{9f}\x{202a}-\x{202e}\x{2066}-\x{2069}])/sprintf("<U+%04X>", ord($1))/ge;
    if (/^diff --git /) { $header = 1 } elsif (/^@@/) { $header = 0 }
    $color = $header ? 1 : /^@@/ ? 36 : /^\+/ ? 32 : /^-/ ? 31 : 0;
    print $ENV{COLOR} && $color ? "\e[${color}m$_\e[0m\n" : "$_\n";
  '
}

read -r number base sha < <(gh pr view ${1+"$1"} --json number,baseRefOid,headRefOid \
  --jq '[.number, .baseRefOid, .headRefOid] | @tsv')

# The run and the diff are both pinned to this commit, so a later push can't be approved by mistake
run=$(gh run list --workflow plan.yaml --commit "$sha" --status waiting --json databaseId --jq '.[0].databaseId // ""')
if [ -z "$run" ]; then
  echo "No plan is waiting for approval on #$number at $sha." >&2
  exit 1
fi

environment=$(gh api "repos/{owner}/{repo}/actions/runs/$run/pending_deployments" \
  --jq '.[] | select(.environment.name == "plan" and .current_user_can_approve) | .environment.id')
if [ -z "$environment" ]; then
  echo "You can't approve run $run." >&2
  exit 1
fi

diff=$(gh api "repos/{owner}/{repo}/compare/$base...$sha" -H "Accept: application/vnd.github.diff")
if [ -z "$diff" ]; then
  echo "The diff for #$number at $sha is empty, so there's nothing to review. Not approving." >&2
  exit 1
fi
printf 'Pull request #%s at %s\n\n' "$number" "$sha"
show_diff <<<"$diff"
echo

read -r -p "Approve the plan for #$number at ${sha:0:7}? [y/N] " answer
if [ "$answer" != y ]; then
  echo "Not approved."
  exit 1
fi

gh api "repos/{owner}/{repo}/actions/runs/$run/pending_deployments" --method POST \
  -F "environment_ids[]=$environment" -f state=approved -f comment="Approved with scripts/approve-plan.sh" >/dev/null
echo "Approved: $(gh run view "$run" --json url --jq .url)"
