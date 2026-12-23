# Reads `tofu show -json` of a plan and prints a Markdown table of each change's action and address, and for updates the
# names of the top-level attributes that change. Never values: CI logs here are public.

# GitHub hides the merge settings from CI's read-only token, so they always look changed there. The last one isn't a
# GitHub setting at all: the provider ignores it, and it shows up alongside the others.
def ignored_repository_attributes:
  [ "allow_auto_merge", "allow_merge_commit", "allow_rebase_merge", "allow_squash_merge", "delete_branch_on_merge",
    "merge_commit_message", "merge_commit_title", "squash_merge_commit_message", "squash_merge_commit_title", "ignore_vulnerability_alerts_during_read" ];

# Ordered from most to least worth a look, which is also the order of the rows
def kinds:
  { "destroy": {rank: 0, icon: "🔴"}, "replace": {rank: 1, icon: "🟠"}, "update": {rank: 2, icon: "🟡"},
    "create": {rank: 3, icon: "🟢"} };

def kind:
  if . == ["delete"] then "destroy"
  elif (index("delete") and index("create")) then "replace"
  else join("/") end;

# Addresses come from the branch being planned, so keep them from breaking out of their table cell
def code: "`" + (gsub("[`\r\n]"; "") | gsub("\\|"; "\\|")) + "`";

# GitHub rejects very long comments. The rows cut are the least destructive ones.
def max_rows: 200;

[ .resource_changes[]?
  | select(.change.actions != ["no-op"] and .change.actions != ["read"])
  | .change as $change
  | (if $change.actions == ["update"] then
      [ (($change.before // {}) + ($change.after // {}) + ($change.after_unknown // {}) | keys[]) as $key
        | select($change.before[$key] != $change.after[$key] or ($change.after_unknown // {})[$key] == true)
        | $key ]
    else [] end) as $changed
  | (if .type == "github_repository" then $changed - ignored_repository_attributes else $changed end) as $names
  # An update that only touched ignored attributes isn't worth a row
  | select($names != [] or $changed == [])
  | ($change.actions | kind) as $kind
  | {kind: $kind, rank: (kinds[$kind].rank // 4), icon: (kinds[$kind].icon // "⚪"), address, names: $names}
]
| sort_by(.rank, .address)
| if . == [] then "✅ No changes."
  else
    (group_by(.rank) | map("\(.[0].icon) **\(length)** to \(.[0].kind)") | join(" · ")),
    "",
    "| | Action | Resource | Changed attributes |",
    "|---|---|---|---|",
    (.[:max_rows][] | "| \(.icon) | \(.kind) | \(.address | code) | \(.names | map(code) | join(", ")) |"),
    (if length > max_rows then "", "…and \(length - max_rows) more. Run the plan locally to see them." else empty end)
  end
