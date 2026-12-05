/**
 * # Security Account Module
 *
 * Applies the per-account security baseline to one member account in one region. Run it with a provider configured for the target account and region.
 *
 * Use one module instance per account and region. AWS allows a single Config recorder per account and region, and this module creates at most one.
 *
 * ## Modes
 *
 * - `org`: baseline only. GuardDuty, Security Hub and Access Analyzer are managed organization-wide by the security-org module.
 * - `account`: baseline plus a GuardDuty detector (foundational detections only by default; the optional features in `guardduty_features` are all disabled unless you set them true), a Security Hub account with the AWS Foundational Security Best Practices standard for the current region, and an ACCOUNT-type IAM Access Analyzer. Each service has its own toggle (`enable_guardduty`, `enable_securityhub`, `enable_access_analyzer`, all default true), so for example a workload account can keep GuardDuty org-managed and run only Security Hub and the analyzer. Security Hub with `enable_config_recorder = false` yields degraded FSBP findings (controls evaluate Config data). Setting a toggle to false on an applied stack destroys that service's resources.
 * - `none`: baseline only.
 *
 * ## Baseline (every mode, each with its own toggle)
 *
 * - `enable_config_recorder`: AWS Config recorder recording all supported resource types, a delivery channel to `config_bucket_name` under `config_s3_key_prefix` (optionally encrypted with `config_kms_key_arn`), and recorder status enabled. Global resource types are recorded only when `include_global_resource_types` is true; set it to false outside the home region. `config_bucket_name` is required when the recorder is on.
 * - `enable_s3_public_access_block`: S3 account-level Block Public Access with all four settings on.
 * - `enable_ebs_encryption`: EBS encryption by default, with an optional `ebs_default_kms_key_arn`.
 *
 * ## Prerequisites
 *
 * - The Config bucket (normally the organization trail bucket) must already allow delivery from this account.
 * - The Config service-linked role `AWSServiceRoleForConfig` must exist. The Config API does not create it. It is referenced by ARN unless `create_config_service_linked_role` is true. Set `create_config_service_linked_role = true` on an account that has never used Config, and leave it false (the default) when the role already exists, because creation fails if it does.
 *
 * This module creates no AWS Backup resources.
*/

data "aws_caller_identity" "current" {
  count = var.create ? 1 : 0
}

data "aws_partition" "current" {
  count = var.create ? 1 : 0
}

data "aws_region" "current" {
  count = var.create ? 1 : 0
}

locals {
  guardduty_features = merge({
    S3_DATA_EVENTS         = false
    EKS_AUDIT_LOGS         = false
    EBS_MALWARE_PROTECTION = false
    RDS_LOGIN_EVENTS       = false
    LAMBDA_NETWORK_LOGS    = false
  }, var.guardduty_features)
  account_mode            = var.create && var.mode == "account"
  guardduty_enabled       = local.account_mode && var.enable_guardduty
  securityhub_enabled     = local.account_mode && var.enable_securityhub
  access_analyzer_enabled = local.account_mode && var.enable_access_analyzer
  config_enabled          = var.create && var.enable_config_recorder
  partition               = one(data.aws_partition.current[*].partition)
  account_id              = one(data.aws_caller_identity.current[*].account_id)
  region                  = one(data.aws_region.current[*].region)
  config_role_arn         = local.config_enabled ? "arn:${local.partition}:iam::${local.account_id}:role/aws-service-role/config.amazonaws.com/AWSServiceRoleForConfig" : null
  fsbp_arn                = local.securityhub_enabled ? "arn:${local.partition}:securityhub:${local.region}::standards/aws-foundational-security-best-practices/v/1.0.0" : null
}

resource "aws_iam_service_linked_role" "config" {
  count = local.config_enabled && var.create_config_service_linked_role ? 1 : 0

  aws_service_name = "config.amazonaws.com"
}

resource "aws_config_configuration_recorder" "this" {
  count = local.config_enabled ? 1 : 0

  name     = var.config_recorder_name
  role_arn = local.config_role_arn

  recording_group {
    all_supported                 = true
    include_global_resource_types = var.include_global_resource_types
  }

  recording_mode {
    recording_frequency = var.recording_frequency
  }

  depends_on = [aws_iam_service_linked_role.config]
}

resource "aws_config_delivery_channel" "this" {
  count = local.config_enabled ? 1 : 0

  name           = var.config_delivery_channel_name
  s3_bucket_name = var.config_bucket_name
  s3_key_prefix  = var.config_s3_key_prefix
  s3_kms_key_arn = var.config_kms_key_arn

  depends_on = [aws_config_configuration_recorder.this]
}

resource "aws_config_configuration_recorder_status" "this" {
  count = local.config_enabled ? 1 : 0

  name       = aws_config_configuration_recorder.this[0].name
  is_enabled = true

  depends_on = [aws_config_delivery_channel.this]
}

resource "aws_s3_account_public_access_block" "this" {
  count = var.create && var.enable_s3_public_access_block ? 1 : 0

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_ebs_encryption_by_default" "this" {
  count = var.create && var.enable_ebs_encryption ? 1 : 0

  enabled = true
}

resource "aws_ebs_default_kms_key" "this" {
  count = var.create && var.enable_ebs_encryption && var.ebs_default_kms_key_arn != null ? 1 : 0

  key_arn = var.ebs_default_kms_key_arn

  depends_on = [aws_ebs_encryption_by_default.this]
}

resource "aws_guardduty_detector" "this" {
  count = local.guardduty_enabled ? 1 : 0

  enable = true
  tags   = var.tags
}

resource "aws_guardduty_detector_feature" "this" {
  for_each = local.guardduty_enabled ? local.guardduty_features : {}

  detector_id = aws_guardduty_detector.this[0].id
  name        = each.key
  status      = each.value ? "ENABLED" : "DISABLED"
}

resource "aws_securityhub_account" "this" {
  count = local.securityhub_enabled ? 1 : 0

  enable_default_standards = false
}

resource "aws_securityhub_standards_subscription" "fsbp" {
  count = local.securityhub_enabled ? 1 : 0

  standards_arn = local.fsbp_arn

  depends_on = [aws_securityhub_account.this]
}

resource "aws_accessanalyzer_analyzer" "this" {
  count = local.access_analyzer_enabled ? 1 : 0

  analyzer_name = var.access_analyzer_name
  type          = "ACCOUNT"
  tags          = var.tags
}
