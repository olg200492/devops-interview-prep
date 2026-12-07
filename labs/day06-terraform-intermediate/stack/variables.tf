variable "project" {
  description = "Project name, used as a prefix"
  type        = string
  default     = "shop"
}

variable "replicas" {
  description = "App replicas for this environment"
  type        = number
}

variable "lb_port" {
  description = "Host port for this environment's load balancer"
  type        = number
}
