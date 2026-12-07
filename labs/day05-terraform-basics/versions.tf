terraform {
  required_version = ">= 1.6"
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0" # pessimistic constraint: >= 3.0, < 4.0
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

# Talks to the Docker engine through /var/run/docker.sock (mounted into the toolbox).
provider "docker" {}
