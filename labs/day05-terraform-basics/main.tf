# A random suffix: shows a resource with no external API, and how values flow between resources.
resource "random_pet" "suffix" {
  length = 1
}

locals {
  name = "${var.app_name}-${random_pet.suffix.id}"
  labels = {
    managed_by  = "terraform"
    environment = var.environment
  }
}

# DATA SOURCE: read something that exists outside Terraform (the registry's current digest).
data "docker_registry_image" "nginx" {
  name = "nginx:${var.nginx_tag}"
}

resource "docker_image" "nginx" {
  name          = data.docker_registry_image.nginx.name
  pull_triggers = [data.docker_registry_image.nginx.sha256_digest] # re-pull when the tag moves
  keep_locally  = true
}

resource "docker_network" "app" {
  name = "${local.name}-net"
}

# COUNT: N identical copies. Each one depends on the image and the network implicitly
# because it references their attributes.
resource "docker_container" "web" {
  count = var.replicas
  name  = "${local.name}-web-${count.index}"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.base_port + count.index
  }

  networks_advanced {
    name = docker_network.app.id
  }

  upload {
    file = "/usr/share/nginx/html/index.html"
    content = templatefile("${path.module}/templates/index.html.tftpl", {
      name        = local.name
      replica     = count.index
      environment = var.environment
    })
  }

  dynamic "labels" {
    for_each = local.labels
    content {
      label = labels.key
      value = labels.value
    }
  }
}
