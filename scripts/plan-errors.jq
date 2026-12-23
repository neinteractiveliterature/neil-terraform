# Reads `tofu plan -json` output and prints, for each error, where it happened and any recognizable error code. The
# messages themselves are never printed: CI logs here are public, and a message can quote values.
select(.type? == "diagnostic" and .diagnostic.severity == "error")
| .diagnostic
| ([.summary, .detail] | map(. // "") | join(" ")) as $text
| [
    $text
    | scan("AccessDenied[A-Za-z]*|UnauthorizedOperation|not authorized to perform: [a-z0-9-]+:[A-Za-z0-9]+|permission denied|StatusCode: [0-9]{3}|\\b(?:401|403|404|429|500)\\b|Unauthorized|Forbidden|Invalid [a-z ]{3,40}")
  ] as $codes
| "\(.address // "(no resource)") \(if .range then "\(.range.filename):\(.range.start.line)" else "" end): \($codes | unique | join(", ") | if . == "" then "no recognized code" else . end)"
