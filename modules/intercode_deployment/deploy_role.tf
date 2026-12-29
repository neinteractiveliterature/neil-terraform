data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

# For the intercode repository's release workflow: run release:perform as a one-off task, then redeploy the services
resource "aws_iam_role" "intercode_ecs_deploy" {
  name = "${var.iam_name_prefix}-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github_actions.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com" }
        StringLike = {
          "token.actions.githubusercontent.com:sub" = "repo:neinteractiveliterature/intercode:ref:refs/tags/*"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "intercode_ecs_deploy" {
  name = "deploy"
  role = aws_iam_role.intercode_ecs_deploy.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
        Resource = [for service in aws_ecs_service.intercode : service.id]
      },
      {
        Effect    = "Allow"
        Action    = "ecs:RunTask"
        Resource  = "${aws_ecs_task_definition.intercode["web"].arn_without_revision}:*"
        Condition = { ArnEquals = { "ecs:cluster" = var.ecs.cluster_arn } }
      },
      {
        Effect    = "Allow"
        Action    = "ecs:DescribeTasks"
        Resource  = "arn:aws:ecs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:task/${var.ecs.cluster_name}/*"
        Condition = { ArnEquals = { "ecs:cluster" = var.ecs.cluster_arn } }
      },
      {
        # These actions don't support resource-level permissions
        Effect   = "Allow"
        Action   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition"]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = "iam:PassRole"
        Resource = [
          aws_iam_role.intercode_ecs_execution.arn,
          aws_iam_role.intercode_ecs_task.arn
        ]
        Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
      },
    ]
  })
}

output "intercode_ecs_deploy_role_arn" {
  description = "ARN of the role the intercode release workflow assumes to deploy to ECS."
  value       = aws_iam_role.intercode_ecs_deploy.arn
}

# The release workflow's ecs-release job is skipped until this is set
resource "github_actions_variable" "intercode_ecs_deploy_role_arn" {
  count = var.github_variables_enabled ? 1 : 0

  repository    = var.github_repo_name
  variable_name = "ECS_DEPLOY_ROLE_ARN"
  value         = aws_iam_role.intercode_ecs_deploy.arn

  # The job needs its permissions as soon as it stops being skipped
  depends_on = [aws_iam_role_policy.intercode_ecs_deploy]
}

# Runs release:perform (database migrations and so on) as a one-off task before the ECS services are updated. The release
# workflow deploys to Fly after this, against the already migrated database.
resource "github_actions_variable" "intercode_ecs_run_release_task" {
  count = var.github_variables_enabled ? 1 : 0

  repository    = var.github_repo_name
  variable_name = "ECS_RUN_RELEASE_TASK"
  value         = "true"
}
