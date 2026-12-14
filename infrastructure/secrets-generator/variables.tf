variable "secrets" {
  type = map(object({
    passwordLength       = optional(number, 32)
    overridesSpecialChar = optional(string, "!#$%&*()-_=+[]{}<>:?")
  }))
  description = "Secrets to be generated"
  default     = {}
}

variable "clustername" {
  type        = string
  description = "Name of Kubernetes Cluster"
}

variable "common_tags" {
  type        = map(any)
  description = "Common tags to be applied to all resources"
  default     = {}
}

variable "secret_reader_arns" {
  type        = list(string)
  description = "List of ARNs that can read the secrets"
  default     = []
}

variable "path_prefix" {
  type        = string
  description = "Secret name prefix, without leading or trailing slash. Defaults to kubernetes/<clustername> when null."
  default     = null

  validation {
    condition     = var.path_prefix == null ? true : (length(var.path_prefix) > 0 && !startswith(var.path_prefix, "/") && !endswith(var.path_prefix, "/"))
    error_message = "path_prefix must be null or a non-empty string that does not start or end with \"/\"."
  }
}
