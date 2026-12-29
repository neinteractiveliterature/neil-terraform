terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
    postgresql = {
      source = "cyrilgdn/postgresql"
    }
  }
}

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "listmonk" {
  bucket = coalesce(var.s3_bucket_name, var.name)
}

resource "aws_iam_group" "listmonk" {
  name = var.name
}

resource "aws_iam_group_policy" "listmonk" {
  name  = var.name
  group = aws_iam_group.listmonk.name

  policy = <<-EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ListmonkS3Access",
      "Effect": "Allow",
      "Action": [
        "s3:GetObjectVersion",
        "s3:DeleteObjectVersion",
        "s3:DeleteObject",
        "s3:GetObject",
        "s3:GetObjectAcl",
        "s3:PutObject",
        "s3:PutObjectAcl",
        "s3:RestoreObject"
      ],
      "Resource": [
        "${aws_s3_bucket.listmonk.arn}/*"
      ]
    },
    {
      "Effect": "Allow",
      "Action": "ses:SendRawEmail",
      "Resource": "*"
    }
  ]
}
EOF
}

resource "aws_iam_user" "listmonk" {
  name = var.name
}

resource "aws_iam_user_group_membership" "listmonk" {
  user   = aws_iam_user.listmonk.name
  groups = [aws_iam_group.listmonk.name]
}

resource "aws_iam_access_key" "listmonk" {
  user = aws_iam_user.listmonk.name
}
