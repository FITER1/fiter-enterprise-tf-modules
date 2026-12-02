/**
 * # Security Org Module
 *
 * Organization-wide GuardDuty, Security Hub and IAM Access Analyzer through a delegated administrator.
 *
 * - Takes two provider aliases: `aws.management` registers the delegated administrator, `aws.admin` holds the admin-side configuration. Pass the same provider twice when the administrator is the management account (default; only valid with `enable_securityhub = false`).
 * - GuardDuty: organization admin, detector and auto-enable `ALL`. Optional protection plans are an opt-in map that defaults off and drives both the administrator's own detector features and the member auto-enable mode.
 * - Security Hub: organization admin, home-region finding aggregator and CENTRAL configuration with one AWS Foundational Security Best Practices policy associated to the target root or OU. When enabled, the delegated administrator must not be the management account (AWS rejects central configuration there: https://docs.aws.amazon.com/securityhub/latest/userguide/start-central-configuration.html); a plan-time precondition enforces it.
 * - Access Analyzer: delegated administrator (skipped for the management account, which cannot be delegated) and an ORGANIZATION analyzer.
 * - Creates no AWS Config recorder; recorders are per member account.
 * - Callers see a "Redundant empty provider block" warning: `providers.tf` carries proxy alias blocks so the module validates standalone in CI.
 *
 * The organization must already trust the guardduty, securityhub and access-analyzer service principals.
 */

data "aws_caller_identity" "management" {
  provider = aws.management
  count    = var.create ? 1 : 0
}

data "aws_caller_identity" "admin" {
  provider = aws.admin
  count    = var.create ? 1 : 0

  lifecycle {
    postcondition {
      condition     = self.account_id == local.admin_account_id
      error_message = "The aws.admin provider is authenticated to account ${self.account_id}, but the delegated administrator is ${local.admin_account_id}."
    }
  }
}

data "aws_region" "admin" {
  provider = aws.admin
  count    = var.create ? 1 : 0
}

data "aws_partition" "admin" {
  provider = aws.admin
  count    = var.create ? 1 : 0
}

locals {
  guardduty_features = merge({
    S3_DATA_EVENTS         = "NONE"
    EKS_AUDIT_LOGS         = "NONE"
    EBS_MALWARE_PROTECTION = "NONE"
    RDS_LOGIN_EVENTS       = "NONE"
    LAMBDA_NETWORK_LOGS    = "NONE"
  }, var.guardduty_features)
  management_account_id = try(data.aws_caller_identity.management[0].account_id, null)
  admin_account_id      = var.admin_account_id != null ? var.admin_account_id : local.management_account_id
  admin_is_management   = local.admin_account_id == local.management_account_id

  guardduty_enabled       = var.create && var.enable_guardduty
  securityhub_enabled     = var.create && var.enable_securityhub
  access_analyzer_enabled = var.create && var.enable_access_analyzer

  region    = try(data.aws_region.admin[0].region, "")
  partition = try(data.aws_partition.admin[0].partition, "aws")
  fsbp_arn  = "arn:${local.partition}:securityhub:${local.region}::standards/aws-foundational-security-best-practices/v/1.0.0"

  linked_regions = [for r in var.securityhub_linked_regions : r if r != local.region]
}

resource "aws_guardduty_organization_admin_account" "this" {
  provider = aws.management
  count    = local.guardduty_enabled ? 1 : 0

  admin_account_id = local.admin_account_id

  depends_on = [aws_guardduty_detector.this]
}

resource "aws_securityhub_organization_admin_account" "this" {
  provider = aws.management
  count    = local.securityhub_enabled ? 1 : 0

  admin_account_id = local.admin_account_id

  depends_on = [aws_securityhub_account.this]

  lifecycle {
    precondition {
      condition     = local.admin_account_id != local.management_account_id
      error_message = "Security Hub central configuration cannot use the management account as delegated administrator. Set admin_account_id to a dedicated security account and pass a matching aws.admin provider, or set enable_securityhub = false."
    }
  }
}

resource "aws_organizations_delegated_administrator" "access_analyzer" {
  provider = aws.management
  count    = local.access_analyzer_enabled && !local.admin_is_management ? 1 : 0

  account_id        = local.admin_account_id
  service_principal = "access-analyzer.amazonaws.com"
}

resource "aws_guardduty_detector" "this" {
  provider = aws.admin
  count    = local.guardduty_enabled ? 1 : 0

  enable = true
  tags   = var.tags

  depends_on = [data.aws_caller_identity.admin]
}

resource "aws_guardduty_detector_feature" "this" {
  provider = aws.admin
  for_each = local.guardduty_enabled ? local.guardduty_features : {}

  detector_id = aws_guardduty_detector.this[0].id
  name        = each.key
  status      = each.value == "NONE" ? "DISABLED" : "ENABLED"
}

resource "aws_guardduty_organization_configuration" "this" {
  provider = aws.admin
  count    = local.guardduty_enabled ? 1 : 0

  detector_id                      = aws_guardduty_detector.this[0].id
  auto_enable_organization_members = "ALL"

  depends_on = [aws_guardduty_organization_admin_account.this]
}

resource "aws_guardduty_organization_configuration_feature" "this" {
  provider = aws.admin
  for_each = local.guardduty_enabled ? local.guardduty_features : {}

  detector_id = aws_guardduty_detector.this[0].id
  name        = each.key
  auto_enable = each.value

  depends_on = [aws_guardduty_organization_configuration.this]
}

resource "aws_securityhub_account" "this" {
  provider = aws.admin
  count    = local.securityhub_enabled ? 1 : 0

  enable_default_standards  = false
  auto_enable_controls      = false
  control_finding_generator = "SECURITY_CONTROL"

  depends_on = [data.aws_caller_identity.admin]

  lifecycle {
    precondition {
      condition     = local.admin_account_id != local.management_account_id
      error_message = "Security Hub central configuration cannot use the management account as delegated administrator. Set admin_account_id to a dedicated security account and pass a matching aws.admin provider, or set enable_securityhub = false."
    }
  }
}

resource "aws_securityhub_finding_aggregator" "this" {
  provider = aws.admin
  count    = local.securityhub_enabled ? 1 : 0

  linking_mode      = length(local.linked_regions) > 0 ? "SPECIFIED_REGIONS" : "NO_REGIONS"
  specified_regions = length(local.linked_regions) > 0 ? local.linked_regions : null

  depends_on = [aws_securityhub_organization_admin_account.this]
}

resource "aws_securityhub_organization_configuration" "this" {
  provider = aws.admin
  count    = local.securityhub_enabled ? 1 : 0

  auto_enable           = false
  auto_enable_standards = "NONE"

  organization_configuration {
    configuration_type = "CENTRAL"
  }

  depends_on = [aws_securityhub_finding_aggregator.this]
}

resource "aws_securityhub_configuration_policy" "fsbp" {
  provider = aws.admin
  count    = local.securityhub_enabled ? 1 : 0

  name        = var.securityhub_policy_name
  description = "AWS Foundational Security Best Practices"

  configuration_policy {
    service_enabled       = true
    enabled_standard_arns = [local.fsbp_arn]

    security_controls_configuration {
      disabled_control_identifiers = []
    }
  }

  depends_on = [aws_securityhub_organization_configuration.this]
}

resource "aws_securityhub_configuration_policy_association" "fsbp" {
  provider = aws.admin
  count    = local.securityhub_enabled ? 1 : 0

  target_id = var.securityhub_target_id
  policy_id = aws_securityhub_configuration_policy.fsbp[0].id

  lifecycle {
    precondition {
      condition     = var.securityhub_target_id != null
      error_message = "securityhub_target_id is required when enable_securityhub is true."
    }
  }
}

resource "aws_accessanalyzer_analyzer" "this" {
  provider = aws.admin
  count    = local.access_analyzer_enabled ? 1 : 0

  analyzer_name = var.access_analyzer_name
  type          = "ORGANIZATION"
  tags          = var.tags

  depends_on = [aws_organizations_delegated_administrator.access_analyzer]
}
