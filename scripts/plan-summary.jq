# Reads `tofu show -json` of a plan and prints each change's action and address, and for updates the names of the
# top-level attributes that change. Never values: CI logs here are public.
.resource_changes[]?
| select(.change.actions != ["no-op"] and .change.actions != ["read"])
| .change as $change
| (if $change.actions == ["update"] then
    [ (($change.before // {}) + ($change.after // {}) + ($change.after_unknown // {}) | keys[]) as $key
      | select($change.before[$key] != $change.after[$key] or ($change.after_unknown // {})[$key] == true)
      | $key ]
  else [] end) as $names
| "\($change.actions | join("/")) \(.address)" + (if $names == [] then "" else " (\($names | join(", ")))" end)
