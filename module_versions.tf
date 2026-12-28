# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "78c6946f465e0053374fd0fca834ea2e02b48b95"
  intercode_ref    = "95959b8d6f9068f2b9552f5b4f8e296bcb74d3fa"
}
