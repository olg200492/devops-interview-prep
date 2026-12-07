# SECRET: read the DB credentials from Vault at plan time. They never appear in code or tfvars.
# Note: they still end up in the state file, which is why state must be encrypted and access-controlled.
data "vault_kv_secret_v2" "db" {
  mount = "secret"
  name  = "lab/db"
}

locals {
  env  = terraform.workspace # "default", "dev", "prod"...
  name = "${var.project}-${local.env}"
}

module "web" {
  source = "../modules/web_cluster" # local module
  # Remote module pinned to a tag (Exercise 2):
  # source = "git::https://github.com/<you>/devops-interview-prep.git//labs/day06-terraform-intermediate/modules/web_cluster?ref=v1.0.0"

  name        = local.name
  replicas    = var.replicas
  lb_port     = var.lb_port
  db_username = data.vault_kv_secret_v2.db.data["username"]
  db_password = data.vault_kv_secret_v2.db.data["password"]
  labels      = { environment = local.env }
}
