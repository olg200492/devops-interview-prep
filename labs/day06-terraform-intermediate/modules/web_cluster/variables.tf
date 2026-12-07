variable "name" {
  description = "Name prefix for all resources in this cluster"
  type        = string
}

variable "replicas" {
  description = "Number of app containers behind the load balancer"
  type        = number
  default     = 2
  validation {
    condition     = var.replicas >= 1 && var.replicas <= 10
    error_message = "replicas must be between 1 and 10."
  }
}

variable "lb_port" {
  description = "Host port the load balancer listens on"
  type        = number
}

variable "db_username" {
  description = "Database user"
  type        = string
  default     = "app"
}

variable "db_password" {
  description = "Database password. Never hardcode; pass it from a secrets manager."
  type        = string
  sensitive   = true
}

variable "labels" {
  description = "Extra labels added to every container"
  type        = map(string)
  default     = {}
}
