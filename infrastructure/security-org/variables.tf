variable "create" {
  description = "Top-level toggle. When false the module creates no resources."
  type        = bool
  default     = true
}

variable "admin_account_id" {
  description = "Delegated administrator account ID for GuardDuty, Security Hub and Access Analyzer. Null uses the management account. Must be the account behind the aws.admin provider."
  type        = string
  default     = null

  validation {
    condition     = var.admin_account_id == null || can(regex("^[0-9]{12}$", var.admin_account_id))
    error_message = "admin_account_id must be a 12-digit AWS account ID or null."
  }
}

variable "enable_guardduty" {
  description = "Configure GuardDuty delegated administration and organization auto-enable."
  type        = bool
  default     = true
}

variable "enable_securityhub" {
  description = "Configure Security Hub delegated administration with CENTRAL configuration."
  type        = bool
  default     = true
}

variable "enable_access_analyzer" {
  description = "Configure Access Analyzer delegated administration and an ORGANIZATION analyzer."
  type        = bool
  default     = true
}

variable "guardduty_features" {
  description = "Optional GuardDuty protection plans (S3_DATA_EVENTS, EKS_AUDIT_LOGS, EBS_MALWARE_PROTECTION, RDS_LOGIN_EVENTS, LAMBDA_NETWORK_LOGS) mapped to their organization auto-enable mode (NEW, ALL or NONE). Omitted plans are NONE, so only foundational detection is on by default."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k in keys(var.guardduty_features) : contains(["S3_DATA_EVENTS", "EKS_AUDIT_LOGS", "EBS_MALWARE_PROTECTION", "RDS_LOGIN_EVENTS", "LAMBDA_NETWORK_LOGS"], k)])
    error_message = "guardduty_features keys must be among S3_DATA_EVENTS, EKS_AUDIT_LOGS, EBS_MALWARE_PROTECTION, RDS_LOGIN_EVENTS, LAMBDA_NETWORK_LOGS."
  }

  validation {
    condition     = alltrue([for v in values(var.guardduty_features) : contains(["NEW", "ALL", "NONE"], v)])
    error_message = "guardduty_features values must be NEW, ALL or NONE."
  }
}

variable "securityhub_linked_regions" {
  description = "Regions linked to the Security Hub finding aggregator in the admin provider's home region. Empty links no regions."
  type        = list(string)
  default     = []
}

variable "securityhub_target_id" {
  description = "Organization root ID (r-xxxx) or OU ID (ou-xxxx) the Security Hub configuration policy is associated to. Required when enable_securityhub is true."
  type        = string
  default     = null
}

variable "securityhub_policy_name" {
  description = "Name of the Security Hub configuration policy."
  type        = string
  default     = "fsbp-baseline"
}

variable "access_analyzer_name" {
  description = "Name of the ORGANIZATION Access Analyzer."
  type        = string
  default     = "organization-analyzer"
}

variable "tags" {
  description = "Tags applied to taggable resources created on the admin provider."
  type        = map(string)
  default     = {}
}
