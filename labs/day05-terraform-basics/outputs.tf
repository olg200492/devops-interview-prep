output "name" {
  value = local.name
}

output "urls" {
  description = "Open from your host browser (or from the toolbox via host.docker.internal)"
  value       = [for c in docker_container.web : "http://localhost:${c.ports[0].external}"]
}

output "image_digest" {
  value = data.docker_registry_image.nginx.sha256_digest
}
