variable "registries_name" {
  type        = list(string)
  description = "(Required) List of ECR Registries to be created"
  default     = []
}

variable "force_delete" {
  type        = bool
  description = "Delete repositories even when they contain images"
  default     = true
}
