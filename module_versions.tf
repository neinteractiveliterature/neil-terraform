# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "37c7a629b428c333420439e18ab6e55a6cc9b4d3"
  intercode_ref    = "607da77e0c429a2e56519c3c7da61bb800a89862"
}
