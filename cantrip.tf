module "cantrip_database" {
  source = "./modules/postgres_database"

  name = "cantrip_production"
  # CREATE is for new schemas and trusted extensions
  privileges = ["CONNECT", "CREATE", "TEMPORARY"]
}

