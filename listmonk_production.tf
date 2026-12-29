module "listmonk_production" {
  source = "./modules/listmonk"

  name                       = "listmonk-production"
  iam_name_prefix            = "listmonk-ecs"
  listmonk_image             = "listmonk/listmonk:v6.1.0"
  s3_bucket_name             = "neil-listmonk-production"
  ssm_parameter_prefix       = "/listmonk_production/"
  ecs_cluster_id             = module.shared_infrastructure.production_ecs_cluster_id
  ecs_capacity_provider_name = module.shared_infrastructure.ecs_capacity_provider_name
  vpc_id                     = module.shared_infrastructure.vpc_id
  db_host                    = module.shared_infrastructure.production_db_address
  db_port                    = module.shared_infrastructure.production_db_port
  db_name                    = "listmonk_production"
  db_user                    = "listmonk_production"
}
