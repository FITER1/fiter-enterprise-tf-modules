variable "secrets" {
  type = map(object({
    passwordLength       = optional(number, 32)
    overridesSpecialChar = optional(string, "!#$%&*()-_=+[]{}<>:?")
    policy               = optional(string, "random")
    generation           = optional(number, 1)
  }))
  description = "Secrets to be generated. policy \"strong\" generates a password with at least one upper, lower, digit and special character and no two identical adjacent characters (Fineract strong policy); it requires 12 <= passwordLength <= 50, ignores overridesSpecialChar, and generation (bump to regenerate) applies only to it."
  default     = {}

  validation {
    condition     = alltrue([for v in var.secrets : contains(["random", "strong"], v.policy)])
    error_message = "secrets policy must be \"random\" or \"strong\"."
  }

  validation {
    condition     = alltrue([for v in var.secrets : v.policy != "strong" || (v.passwordLength >= 12 && v.passwordLength <= 50)])
    error_message = "secrets with policy \"strong\" require 12 <= passwordLength <= 50."
  }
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
