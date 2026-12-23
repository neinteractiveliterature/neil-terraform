# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "78c6946f465e0053374fd0fca834ea2e02b48b95"
  intercode_ref    = "5d02be400c7efcb92a1171642b987fdcdbb972d1"
}
