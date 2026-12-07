output "lb_url" {
  description = "Load balancer URL (from the host)"
  value       = "http://localhost:${var.lb_port}"
}

output "app_containers" {
  description = "Names of the app replicas"
  value       = docker_container.app[*].name
}

output "db_container" {
  description = "Name of the database container"
  value       = docker_container.db.name
}
