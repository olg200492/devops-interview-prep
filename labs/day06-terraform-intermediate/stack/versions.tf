terraform {
  required_version = ">= 1.10" # S3 native lock files need 1.10+

  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
  }

  # REMOTE STATE: shared, versioned, locked. Here an S3-compatible mock; on AWS just delete
  # the endpoints/skip_* lines. Credentials come from AWS_ACCESS_KEY_ID/AWS_SECRET_ACCESS_KEY.
  backend "s3" {
    bucket       = "tfstate"
    key          = "web-cluster/terraform.tfstate" # workspaces go to env:/<name>/web-cluster/...
    region       = "us-east-1"
    use_lockfile = true # writes <key>.tflock with a conditional PUT (replaces DynamoDB locking)
    encrypt      = true

    endpoints                   = { s3 = "http://s3:5000" }
    use_path_style              = true
    skip_credentials_validation = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

provider "docker" {}

# Reads VAULT_ADDR and VAULT_TOKEN from the environment. Never put tokens in code.
provider "vault" {}
