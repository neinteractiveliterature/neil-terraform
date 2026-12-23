resource "aws_iam_group" "ops_admin" {
  name = "ops-admin"
}

resource "aws_iam_group_policy_attachment" "ops_admin_administrator_access" {
  group      = aws_iam_group.ops_admin.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}
