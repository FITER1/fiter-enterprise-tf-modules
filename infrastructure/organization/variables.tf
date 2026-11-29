variable "create" {
  description = "Master toggle. When false the module plans no resources and outputs are null or empty."
  type        = bool
  default     = true
}

variable "mode" {
  description = "`create` manages the organization, Workloads OU and member accounts. `reference` only reads an existing organization and OU."
  type        = string
  default     = "create"

  validation {
    condition     = contains(["create", "reference"], var.mode)
    error_message = "mode must be either \"create\" or \"reference\"."
  }
}

variable "service_access_principals" {
  description = "Service principals granted trusted access to the organization (create mode) or required to already have it (reference mode)."
  type        = list(string)
  default = [
    "cloudtrail.amazonaws.com",
    "guardduty.amazonaws.com",
    "securityhub.amazonaws.com",
    "config.amazonaws.com",
    "sso.amazonaws.com",
    "access-analyzer.amazonaws.com",
  ]
}

variable "extra_service_access_principals" {
  description = "Additional service principals appended to `service_access_principals`."
  type        = list(string)
  default     = []
}

variable "extra_enabled_policy_types" {
  description = "Additional policy types enabled on the root (create mode) besides `SERVICE_CONTROL_POLICY`."
  type        = list(string)
  default     = []
}

variable "workloads_ou_name" {
  description = "Name of the Workloads OU. Created in create mode, looked up in reference mode."
  type        = string
  default     = "Workloads"
}

variable "workloads_ou_parent_id" {
  description = "Parent ID used to look up the Workloads OU in reference mode. Defaults to the organization root."
  type        = string
  default     = null
}

variable "member_accounts" {
  description = "Member accounts to create (create mode), keyed by a stable identifier. `parent_id` overrides the Workloads OU as the parent."
  type = map(object({
    name      = string
    email     = string
    parent_id = optional(string)
  }))
  default = {}
}

variable "account_ids" {
  description = "Existing member account IDs keyed by the same identifiers as `member_accounts` (reference mode). Ignored in create mode."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for id in values(var.account_ids) : can(regex("^[0-9]{12}$", id))])
    error_message = "account_ids values must be 12-digit AWS account IDs."
  }
}

variable "tags" {
  description = "Tags applied to the OU and member accounts."
  type        = map(string)
  default     = {}
}
