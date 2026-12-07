output "url" {
  description = "Load balancer URL"
  value       = module.web.lb_url
}

output "apps" {
  description = "App container names"
  value       = module.web.app_containers
}

output "workspace" {
  description = "Current workspace"
  value       = terraform.workspace
}
