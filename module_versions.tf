# The commits that NEIL module sources are pinned to. scripts/bump-modules.sh rewrites these. They are locals rather
# than variables so that they can't be overridden from the command line or a tfvars file.
locals {
  neil_modules_ref = "dbb42ff966a607a15263c0ad85a6ce050a4dbf35"
  intercode_ref    = "607da77e0c429a2e56519c3c7da61bb800a89862"
}
