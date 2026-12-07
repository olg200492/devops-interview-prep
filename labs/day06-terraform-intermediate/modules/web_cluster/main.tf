# A 3-tier "web cluster": load balancer -> N app replicas -> database, on a private network.
# Only the load balancer publishes a port, like a public LB in front of private subnets.

locals {
  labels    = merge({ managed_by = "terraform", cluster = var.name }, var.labels)
  app_names = [for i in range(var.replicas) : "${var.name}-app-${i}"]
}

resource "docker_network" "this" {
  name = "${var.name}-net"
}

resource "docker_image" "nginx" {
  name         = "nginx:1.27-alpine"
  keep_locally = true
}

resource "docker_image" "postgres" {
  name         = "postgres:16-alpine"
  keep_locally = true
}

# ---------- data tier
resource "docker_container" "db" {
  name  = "${var.name}-db"
  image = docker_image.postgres.image_id
  env = [
    "POSTGRES_USER=${var.db_username}",
    "POSTGRES_PASSWORD=${var.db_password}",
    "POSTGRES_DB=app",
  ]
  networks_advanced {
    name    = docker_network.this.id
    aliases = ["db"]
  }
  healthcheck {
    test     = ["CMD-SHELL", "pg_isready -U ${var.db_username}"]
    interval = "5s"
    retries  = 10
  }
  dynamic "labels" {
    for_each = merge(local.labels, { tier = "db" })
    content {
      label = labels.key
      value = labels.value
    }
  }
}

# ---------- app tier
resource "docker_container" "app" {
  count = var.replicas
  name  = local.app_names[count.index]
  image = docker_image.nginx.image_id
  env   = ["DB_HOST=db", "DB_USER=${var.db_username}"]

  networks_advanced {
    name = docker_network.this.id
  }
  upload {
    file    = "/usr/share/nginx/html/index.html"
    content = "<h1>${local.app_names[count.index]}</h1><p>cluster ${var.name}</p>\n"
  }
  dynamic "labels" {
    for_each = merge(local.labels, { tier = "app" })
    content {
      label = labels.key
      value = labels.value
    }
  }
  depends_on = [docker_container.db] # explicit: a start-order dependency the code can't infer
}

# ---------- load balancer tier
resource "docker_container" "lb" {
  name  = "${var.name}-lb"
  image = docker_image.nginx.image_id
  ports {
    internal = 80
    external = var.lb_port
  }
  networks_advanced {
    name = docker_network.this.id
  }
  upload {
    file    = "/etc/nginx/conf.d/default.conf"
    content = templatefile("${path.module}/templates/lb.conf.tftpl", { backends = docker_container.app[*].name })
  }
  dynamic "labels" {
    for_each = merge(local.labels, { tier = "lb" })
    content {
      label = labels.key
      value = labels.value
    }
  }
}
