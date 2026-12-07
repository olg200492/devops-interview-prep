variable "app_name" {
  description = "Prefix for every resource name"
  type        = string
  default     = "tf-lab"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.app_name))
    error_message = "app_name must be 3-21 chars: lowercase letters, digits, dashes."
  }
}

variable "replicas" {
  description = "How many web containers to run"
  type        = number
  default     = 2
}

variable "base_port" {
  description = "First host port; replica N listens on base_port + N"
  type        = number
  default     = 8081
}

variable "nginx_tag" {
  description = "nginx image tag"
  type        = string
  default     = "1.27-alpine"
}

variable "environment" {
  type    = string
  default = "dev"
}
