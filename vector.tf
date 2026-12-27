# Logs that Vector shipped from Fly apps. Kept until they age out under the retention period.
resource "aws_cloudwatch_log_group" "fly_apps" {
  name = "fly_apps"

  tags = {
    Environment = "production"
  }

  retention_in_days = 30
}
