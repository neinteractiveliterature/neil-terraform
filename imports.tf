moved {
  from = github_repository.neil_terraform
  to   = module.infrastructure_repo.github_repository.this
}

moved {
  from = aws_iam_role.ci_plan
  to   = module.infrastructure_repo.aws_iam_role.ci_plan
}

moved {
  from = aws_iam_role_policy.ci_plan
  to   = module.infrastructure_repo.aws_iam_role_policy.ci_plan
}

moved {
  from = aws_iam_role_policy_attachment.ci_plan
  to   = module.infrastructure_repo.aws_iam_role_policy_attachment.ci_plan
}

moved {
  from = aws_iam_role_policy_attachment.ci_plan_read_only
  to   = module.infrastructure_repo.aws_iam_role_policy_attachment.ci_plan_read_only
}

moved {
  from = github_repository_environment.plan
  to   = module.infrastructure_repo.github_repository_environment.plan
}

moved {
  from = github_repository_ruleset.main_history
  to   = module.infrastructure_repo.github_repository_ruleset.main_history
}

moved {
  from = github_repository_ruleset.main_review
  to   = module.infrastructure_repo.github_repository_ruleset.main_review
}

moved {
  from = github_workflow_repository_permissions.neil_terraform
  to   = module.infrastructure_repo.github_workflow_repository_permissions.this
}
