# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "6b6ddc0c592b79a946e35c1369109608c27ce81f"
  intercode_ref    = "607da77e0c429a2e56519c3c7da61bb800a89862"
}
