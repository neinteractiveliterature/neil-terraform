module "production_ecs_cluster" {
  source = "../ecs_cluster"

  name                 = "neil-production"
  vpc_id               = aws_vpc.main.id
  alarms_sns_topic_arn = var.ecs_cluster_alarms_sns_topic_arn

  ingress = var.production_ecs_cluster_ingress
}
