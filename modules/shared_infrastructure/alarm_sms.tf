# Texts CloudWatch alarms via Twilio, alongside the email subscriptions on the
# shared alarm topic. The function reads its settings from SSM when it runs.
# Create these SecureString parameters by hand:
#   /neil-terraform/alarm_sms_twilio_api_key_sid
#   /neil-terraform/alarm_sms_twilio_api_key_secret
#   /neil-terraform/alarm_sms_to  (E.164 number)

# The other two settings come from what OpenTofu already knows about Twilio
resource "aws_ssm_parameter" "alarm_sms_twilio_account_sid" {
  name  = "/neil-terraform/alarm_sms_twilio_account_sid"
  type  = "String"
  value = local.twilio_account_sid
}

resource "aws_ssm_parameter" "alarm_sms_from" {
  name  = "/neil-terraform/alarm_sms_from"
  type  = "String"
  value = twilio_messaging_service.charity.sid
}

data "archive_file" "alarm_sms" {
  type        = "zip"
  source_file = "${path.module}/lambda/alarm_sms/index.mjs"
  output_path = "${path.module}/.terraform/tmp/alarm_sms.zip"
}

resource "aws_cloudwatch_log_group" "alarm_sms" {
  name              = "/aws/lambda/alarm_sms"
  retention_in_days = 30
}

resource "aws_iam_role" "alarm_sms" {
  name = "alarm_sms_lambda"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "alarm_sms" {
  name = "alarm_sms"
  role = aws_iam_role.alarm_sms.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ssm:GetParameters"
        Resource = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter/neil-terraform/alarm_sms_*"
      },
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.alarm_sms.arn}:*"
      },
    ]
  })
}

resource "aws_lambda_function" "alarm_sms" {
  function_name    = "alarm_sms"
  description      = "Texts CloudWatch alarms via Twilio"
  filename         = data.archive_file.alarm_sms.output_path
  source_code_hash = data.archive_file.alarm_sms.output_base64sha256
  handler          = "index.handler"
  runtime          = "nodejs24.x"
  role             = aws_iam_role.alarm_sms.arn
  memory_size      = 256
  timeout          = 15

  environment {
    variables = {
      SSM_PREFIX = "/neil-terraform/alarm_sms_"
    }
  }

  depends_on = [aws_cloudwatch_log_group.alarm_sms, aws_iam_role_policy.alarm_sms]
}

resource "aws_lambda_permission" "alarm_sms" {
  for_each = toset(var.sms_alarm_topic_arns)

  statement_id  = "AllowAlarmTopic"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.alarm_sms.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = each.key
}

resource "aws_sns_topic_subscription" "alarm_sms" {
  for_each = toset(var.sms_alarm_topic_arns)

  topic_arn = each.key
  protocol  = "lambda"
  endpoint  = aws_lambda_function.alarm_sms.arn

  depends_on = [aws_lambda_permission.alarm_sms]
}
