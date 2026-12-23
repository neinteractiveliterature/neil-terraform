# Reads `tofu show -json` of a plan and prints each change's action and address, and for updates the names of the
# top-level attributes that change. Never values: CI logs here are public.

# GitHub hides these from CI's read-only token, so they always look changed there
def hidden_merge_settings:
  [ "allow_auto_merge", "allow_merge_commit", "allow_rebase_merge", "allow_squash_merge", "delete_branch_on_merge",
    "merge_commit_message", "merge_commit_title", "squash_merge_commit_message", "squash_merge_commit_title" ];

.resource_changes[]?
| select(.change.actions != ["no-op"] and .change.actions != ["read"])
| .change as $change
| (if $change.actions == ["update"] then
    [ (($change.before // {}) + ($change.after // {}) + ($change.after_unknown // {}) | keys[]) as $key
      | select($change.before[$key] != $change.after[$key] or ($change.after_unknown // {})[$key] == true)
      | $key ]
  else [] end) as $changed
| (if .type == "github_repository" then $changed - hidden_merge_settings else $changed end) as $names
# An update that only touched hidden settings isn't worth a line
| select($names != [] or $changed == [])
| "\($change.actions | join("/")) \(.address)" + (if $names == [] then "" else " (\($names | join(", ")))" end)
