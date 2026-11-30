variable "create" {
  description = "Master toggle. When false the module plans no resources and outputs are empty."
  type        = bool
  default     = true
}

variable "name_prefix" {
  description = "Prefix added to every policy name."
  type        = string
  default     = ""
}

variable "target_ids" {
  description = "Organization root, OU or account IDs every policy is attached to. Typically the Workloads OU ID. Order matters: reordering re-keys the attachments."
  type        = list(string)

  validation {
    condition     = length(var.target_ids) == length(distinct(var.target_ids))
    error_message = "target_ids must not contain duplicates."
  }
}

variable "exempt_principal_arns" {
  description = "Principal ARN patterns exempted from the leave-organization, security-service and region built-ins through an ArnNotLike condition on aws:PrincipalArn. Never applied to deny_root_actions. An empty list removes the condition."
  type        = list(string)
  default     = ["arn:aws:iam::*:role/OrganizationAccountAccessRole"]
}

variable "deny_leave_organization" {
  description = "Create the policy denying organizations:LeaveOrganization."
  type        = bool
  default     = true
}

variable "protect_security_services" {
  description = "Create the policy denying destructive actions on CloudTrail, GuardDuty, Security Hub, AWS Config and IAM Access Analyzer."
  type        = bool
  default     = true
}

variable "region_allowlist" {
  description = "Create the policy denying every action outside allowed_regions except the global services in the NotAction list."
  type        = bool
  default     = false
}

variable "allowed_regions" {
  description = "Regions permitted when region_allowlist is true. Must be non-empty in that case."
  type        = list(string)
  default     = []

  validation {
    condition     = !var.region_allowlist || length(var.allowed_regions) > 0
    error_message = "allowed_regions must not be empty when region_allowlist is true."
  }
}

variable "deny_root_actions" {
  description = "Create the policy denying every action to the root user of member accounts. Root is never exempted by exempt_principal_arns."
  type        = bool
  default     = true
}

variable "custom_policies" {
  description = "Additional SCPs keyed by name. content is a JSON policy document of at most 5120 characters."
  type = map(object({
    description = string
    content     = string
  }))
  default = {}

  validation {
    condition     = alltrue([for k, v in var.custom_policies : can(jsondecode(v.content))])
    error_message = "Every custom policy content must be valid JSON."
  }

  validation {
    condition     = alltrue([for k, v in var.custom_policies : length(v.content) <= 5120])
    error_message = "Every custom policy content must be at most 5120 characters."
  }

  validation {
    condition     = length(setintersection(keys(var.custom_policies), ["deny-leave-organization", "protect-security-services", "region-allowlist", "deny-root-actions"])) == 0
    error_message = "Custom policy names must not collide with the built-in policy names."
  }
}

variable "tags" {
  description = "Tags applied to every policy."
  type        = map(string)
  default     = {}
}
