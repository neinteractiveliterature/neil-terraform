# Lets GitHub Actions run `tofu plan` on pull requests (.github/workflows/plan.yaml). This repository is public, so the
# role can only be assumed from the "plan" environment, which needs a reviewer's approval for every run.
#
# This role is powerful despite its purpose: it can read the state and every secret, and it signs in to the database as
# neiladmin, because the postgresql provider has to in order to refresh. Approving a run means trusting the branch's code
# with all of that.

data "github_user" "plan_reviewer" {
  username = "nbudin"
}

resource "github_repository_environment" "plan" {
  repository          = "neil-terraform"
  environment         = "plan"
  can_admins_bypass   = false
  prevent_self_review = false

  reviewers {
    users = [data.github_user.plan_reviewer.id]
  }
}

resource "aws_iam_role" "ci_plan" {
  name = "neil-terraform-ci-plan"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = module.github-oidc.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:neinteractiveliterature/neil-terraform:environment:${github_repository_environment.plan.environment}"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ci_plan_read_only" {
  role       = aws_iam_role.ci_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "aws_iam_role_policy" "ci_plan" {
  name = "plan"
  role = aws_iam_role.ci_plan.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ConnectToDatabaseForRefresh"
        Effect   = "Allow"
        Action   = "rds-db:connect"
        Resource = "arn:aws:rds-db:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:dbuser:${aws_db_instance.neil_production.resource_id}/neiladmin"
      },
      {
        # ReadOnlyAccess would otherwise include every object in every bucket, user uploads among them
        Sid         = "NoObjectReadsOutsideState"
        Effect      = "Deny"
        Action      = ["s3:GetObject", "s3:GetObjectVersion"]
        NotResource = "${aws_s3_bucket.neil-terraform-state.arn}/*"
      },
    ]
  })
}
