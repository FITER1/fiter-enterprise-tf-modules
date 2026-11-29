variable "create" {
  description = "Master toggle. When false the module plans no resources and outputs are null or empty."
  type        = bool
  default     = true
}

variable "name" {
  description = "Name of the trail. Also the prefix of the default bucket name and the KMS alias."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9._-]{2,127}$", var.name))
    error_message = "name must be 3 to 128 characters of letters, numbers, periods, underscores and hyphens, starting with a letter or number."
  }
}

variable "organization_id" {
  description = "ID of the AWS Organization (o-xxxxxxxxxx). Pass a literal or the organization module output. Used for the delivery prefix and the aws:PrincipalOrgID and aws:SourceOrgID conditions."
  type        = string

  validation {
    condition     = can(regex("^o-[a-z0-9]{10,32}$", var.organization_id))
    error_message = "organization_id must look like o-xxxxxxxxxx."
  }
}

variable "bucket_name" {
  description = "Name of the log bucket. Defaults to `<name>-logs-<management-account-id>`."
  type        = string
  default     = null
}

variable "force_destroy" {
  description = "Allow Terraform to delete the log bucket while it still holds objects. Keep false for audit logs."
  type        = bool
  default     = false
}

variable "log_retention_days" {
  description = "Days after which log objects expire. Required, no default: retention is a compliance decision."
  type        = number

  validation {
    condition     = var.log_retention_days >= 1 && floor(var.log_retention_days) == var.log_retention_days
    error_message = "log_retention_days must be a whole number of days, at least 1."
  }
}

variable "log_transitions" {
  description = "Storage class transitions applied to log objects."
  type = list(object({
    days          = number
    storage_class = string
  }))
  default = [
    {
      days          = 90
      storage_class = "GLACIER"
    },
  ]
}

variable "noncurrent_version_expiration_days" {
  description = "Days after which noncurrent object versions expire."
  type        = number
  default     = 30
}

variable "kms_key_arn" {
  description = "ARN of an existing KMS key to encrypt the trail and bucket. When null the module creates a key. The key policy must grant what the `kms_key_policy_json` output renders."
  type        = string
  default     = null
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period before the module-created KMS key is deleted."
  type        = number
  default     = 30
}

variable "log_reader_principal_arns" {
  description = "ARNs (wildcards allowed) of principals in the organization allowed to decrypt the logs. Empty means no decrypt grant beyond the account root."
  type        = list(string)
  default     = []
}

variable "config_delivery_enabled" {
  description = "Allow AWS Config in any organization account to deliver to this bucket under the `config/` prefix and use the key."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to every taggable resource."
  type        = map(string)
  default     = {}
}
