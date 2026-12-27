output "service_ids" {
  value = [for service in aws_ecs_service.intercode : service.id]
}

output "web_task_definition_arn_without_revision" {
  value = aws_ecs_task_definition.intercode["web"].arn_without_revision
}

output "role_arns" {
  value = [aws_iam_role.intercode_ecs_execution.arn, aws_iam_role.intercode_ecs_task.arn]
}
