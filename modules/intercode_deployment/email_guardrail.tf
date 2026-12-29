# A Deny overrides the permission to send that intercode_aws_resources grants
resource "aws_iam_group_policy" "email_simulator_only" {
  count = var.email_simulator_only ? 1 : 0

  name  = "email-simulator-only"
  group = module.intercode_aws_resources.iam_group_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Rejects the whole message if any recipient is someone else
        Sid       = "OnlyEmailTheSimulator"
        Effect    = "Deny"
        Action    = ["ses:SendEmail", "ses:SendRawEmail"]
        Resource  = "*"
        Condition = { "ForAnyValue:StringNotLike" = { "ses:Recipients" = "*@simulator.amazonses.com" } }
      },
      {
        Sid      = "NoBounces"
        Effect   = "Deny"
        Action   = "ses:SendBounce"
        Resource = "*"
      },
    ]
  })
}
