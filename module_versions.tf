# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "dae7ed09eea68229d3cea36a8eadb771cf49413a"
  intercode_ref    = "ef5f2437e68225f4144eb21275b2e9710436f664"
}
