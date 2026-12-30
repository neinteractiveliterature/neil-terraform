# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "e6d6706983dcb8c10c9c0191de35a74004cfb73f"
  intercode_ref    = "607da77e0c429a2e56519c3c7da61bb800a89862"
}
