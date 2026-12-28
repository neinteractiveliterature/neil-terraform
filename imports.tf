import {
  id = "/listmonk_production/db_password"
  to = module.listmonk_production.aws_ssm_parameter.listmonk_db_password
}

import {
  id = "listmonk_production"
  to = module.listmonk_production.postgresql_role.listmonk
}

moved {
  from = aws_cloudwatch_log_group.listmonk_ecs
  to   = module.listmonk_production.aws_cloudwatch_log_group.listmonk_ecs
}

moved {
  from = aws_ecs_service.listmonk
  to   = module.listmonk_production.aws_ecs_service.listmonk
}

moved {
  from = aws_ecs_task_definition.listmonk
  to = module.listmonk_production.aws_ecs_task_definition.listmonk
}

moved {
  from = aws_iam_access_key.listmonk_production
  to = module.listmonk_production.aws_iam_access_key.listmonk
}

moved {
  from = aws_iam_group.listmonk_production
  to = module.listmonk_production.aws_iam_group.listmonk
}

moved {
  from = aws_iam_group_policy.listmonk_production
  to = module.listmonk_production.aws_iam_group_policy.listmonk
}

moved {
  from = aws_iam_user.listmonk_production
  to = module.listmonk_production.aws_iam_user.listmonk
}

moved {
  from = aws_iam_user_group_membership.listmonk_production
  to = module.listmonk_production.aws_iam_user_group_membership.listmonk
}

moved {
  from = aws_iam_role.listmonk_ecs_execution
  to = module.listmonk_production.aws_iam_role.listmonk_ecs_execution
}

moved {
  from = aws_iam_role_policy.listmonk_ecs_execution
  to = module.listmonk_production.aws_iam_role_policy.listmonk_ecs_execution
}

moved {
  from = aws_lb_listener_rule.listmonk
  to = module.listmonk_production.aws_lb_listener_rule.listmonk
}

moved {
  from = aws_lb_target_group.listmonk
  to = module.listmonk_production.aws_lb_target_group.listmonk
}

moved {
  from = aws_s3_bucket.listmonk_production
  to = module.listmonk_production.aws_s3_bucket.listmonk
}

moved {
  from = postgresql_database.production["listmonk_production"]
  to   = module.listmonk_production.postgresql_database.listmonk
}
moved {
  from = postgresql_grant.production_connect["listmonk_production/self"]
  to   = module.listmonk_production.postgresql_grant.listmonk_connect["listmonk_production"]
}
moved {
  from = postgresql_grant.production_connect["listmonk_production/neiladmin"]
  to   = module.listmonk_production.postgresql_grant.listmonk_connect["neiladmin"]
}
moved {
  from = postgresql_grant.production_public_revoke["listmonk_production"]
  to   = module.listmonk_production.postgresql_grant.listmonk_public_revoke
}
