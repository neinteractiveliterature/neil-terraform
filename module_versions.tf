# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "dae7ed09eea68229d3cea36a8eadb771cf49413a"
  intercode_ref    = "607da77e0c429a2e56519c3c7da61bb800a89862"
}
