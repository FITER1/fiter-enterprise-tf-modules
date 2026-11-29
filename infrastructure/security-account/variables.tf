variable "create" {
  description = "Master toggle. When false the module creates no resources and reads no data sources."
  type        = bool
  default     = true
}

variable "mode" {
  description = "Security service mode. org: baseline only, org-level services come from security-org. account: baseline plus GuardDuty, Security Hub and Access Analyzer in this account. none: baseline only."
  type        = string
  default     = "org"

  validation {
    condition     = contains(["org", "account", "none"], var.mode)
    error_message = "mode must be one of org, account or none."
  }
}

variable "enable_config_recorder" {
  description = "Create the AWS Config recorder, delivery channel and recorder status."
  type        = bool
  default     = true
}

variable "config_recorder_name" {
  description = "Name of the Config recorder."
  type        = string
  default     = "default"
}

variable "config_delivery_channel_name" {
  description = "Name of the Config delivery channel."
  type        = string
  default     = "default"
}

variable "config_bucket_name" {
  description = "S3 bucket that receives Config snapshots and history, normally the organization trail bucket. Required when enable_config_recorder is true."
  type        = string
  default     = null

  validation {
    condition     = !var.create || !var.enable_config_recorder || (var.config_bucket_name != null && var.config_bucket_name != "")
    error_message = "config_bucket_name is required when enable_config_recorder is true."
  }
}

variable "config_s3_key_prefix" {
  description = "Key prefix for Config delivery in the bucket."
  type        = string
  default     = "config"
}

variable "config_kms_key_arn" {
  description = "KMS key ARN used by the delivery channel to encrypt objects. Null uses the bucket default."
  type        = string
  default     = null
}

variable "create_config_service_linked_role" {
  description = "Create the AWSServiceRoleForConfig service-linked role. Leave false when it already exists."
  type        = bool
  default     = false
}

variable "include_global_resource_types" {
  description = "Record global resource types such as IAM. Set false in every region except the home region."
  type        = bool
  default     = true
}

variable "recording_frequency" {
  description = "Config recording frequency, CONTINUOUS or DAILY."
  type        = string
  default     = "CONTINUOUS"

  validation {
    condition     = contains(["CONTINUOUS", "DAILY"], var.recording_frequency)
    error_message = "recording_frequency must be CONTINUOUS or DAILY."
  }
}

variable "enable_s3_public_access_block" {
  description = "Enable S3 account-level Block Public Access with all four settings on."
  type        = bool
  default     = true
}

variable "enable_ebs_encryption" {
  description = "Enable EBS encryption by default in this region."
  type        = bool
  default     = true
}

variable "ebs_default_kms_key_arn" {
  description = "KMS key ARN to use as the EBS default key. Null keeps the AWS managed key."
  type        = string
  default     = null
}

variable "access_analyzer_name" {
  description = "Name of the ACCOUNT-type Access Analyzer created in account mode."
  type        = string
  default     = "account-analyzer"
}

variable "tags" {
  description = "Tags applied to resources that support them."
  type        = map(string)
  default     = {}
}
