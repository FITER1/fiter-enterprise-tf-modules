/**
 * # SCP Module
 *
 * Creates service control policies and attaches them to organization targets (typically the Workloads OU). Run it in the management account with the `SERVICE_CONTROL_POLICY` policy type enabled on the root (the `organization` module does this).
 *
 * ## Built-in policies
 *
 * | Toggle | Default | Effect |
 * |---|---|---|
 * | `deny_leave_organization` | `true` | Denies `organizations:LeaveOrganization`. |
 * | `protect_security_services` | `true` | Denies stopping or deleting CloudTrail trails, GuardDuty detectors and members, Security Hub and its standards, AWS Config recorders and delivery channels, and IAM Access Analyzer analyzers. `config:Put*` is not denied so the recorder can still be created. |
 * | `region_allowlist` | `false` | Denies everything except global services outside `allowed_regions`. `allowed_regions` is required when enabled. |
 * | `deny_root_actions` | `true` | Denies every action to the root user of member accounts. |
 *
 * `exempt_principal_arns` (default `OrganizationAccountAccessRole`) is applied as an `ArnNotLike` condition on `aws:PrincipalArn` to the first three built-ins. It is never applied to `deny_root_actions`. Add your security and deployment automation roles to it: `protect_security_services` also denies in-place updates (for example `guardduty:UpdateDetector`, `cloudtrail:UpdateTrail`), so any role that changes or destroys the security baseline must be exempt.
 *
 * `deny_root_actions` has no exemption. Recovery that needs member-account root means detaching or disabling the policy from the management account first. Test centralized root access (`sts:AssumeRoot`) against it in Development before relying on it.
 *
 * `custom_policies` adds further policies keyed by name. Every policy is attached to every ID in `target_ids`. Each policy document must be at most 5120 characters; the module fails the plan otherwise.
 *
 * The region list follows the AWS example "Deny access to AWS based on the requested AWS Region" (https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps_examples_general.html), extended with `account:*`, `access-analyzer:*` and `sso:*`. Review it against the services you use.
 *
 * ## Limitations
 *
 * - SCPs grant no permissions. They only limit what IAM policies can allow.
 * - SCPs do not apply to the management account.
 * - Service-linked roles are not restricted by SCPs.
 * - SCPs do not replace IAM policies, S3 Block Public Access, resource policies or network controls.
 *
 * Test every change in the Development account before attaching it to Production, and check emergency access and service-managed operations first. A region allowlist in particular can break services that call other Regions.
*/

locals {
  exempt_condition = {
    for k, v in { ArnNotLike = { "aws:PrincipalArn" = var.exempt_principal_arns } } : k => v
    if length(var.exempt_principal_arns) > 0
  }

  exempt_block = {
    for k, v in { Condition = local.exempt_condition } : k => v
    if length(local.exempt_condition) > 0
  }

  global_service_actions = [
    "a4b:*", "access-analyzer:*", "account:*", "acm:*", "aws-marketplace-management:*", "aws-marketplace:*",
    "aws-portal:*", "budgets:*", "ce:*", "chime:*", "cloudfront:*", "config:*", "cur:*", "directconnect:*",
    "ec2:DescribeRegions", "ec2:DescribeTransitGateways", "ec2:DescribeVpnGateways", "fms:*",
    "globalaccelerator:*", "health:*", "iam:*", "importexport:*", "kms:*", "mobileanalytics:*",
    "networkmanager:*", "organizations:*", "pricing:*", "route53-recovery-cluster:*",
    "route53-recovery-control-config:*", "route53-recovery-readiness:*", "route53:*", "route53domains:*",
    "s3:GetAccountPublic*", "s3:ListAllMyBuckets", "s3:ListMultiRegionAccessPoints", "s3:PutAccountPublic*",
    "shield:*", "sso:*", "sts:*", "support:*", "trustedadvisor:*", "waf-regional:*", "waf:*", "wafv2:*",
    "wellarchitected:*",
  ]

  builtin_documents = {
    "deny-leave-organization" = {
      enabled     = var.deny_leave_organization
      description = "Prevent member accounts from leaving the organization."
      document = {
        Version = "2012-10-17"
        Statement = [merge({
          Sid      = "DenyLeaveOrganization"
          Effect   = "Deny"
          Action   = ["organizations:LeaveOrganization"]
          Resource = "*"
        }, local.exempt_block)]
      }
    }
    "protect-security-services" = {
      enabled     = var.protect_security_services
      description = "Prevent disabling or deleting CloudTrail, GuardDuty, Security Hub, Config and Access Analyzer."
      document = {
        Version = "2012-10-17"
        Statement = [merge({
          Sid    = "ProtectSecurityServices"
          Effect = "Deny"
          Action = [
            "cloudtrail:StopLogging",
            "cloudtrail:DeleteTrail",
            "cloudtrail:UpdateTrail",
            "cloudtrail:PutEventSelectors",
            "cloudtrail:PutInsightSelectors",
            "guardduty:DeleteDetector",
            "guardduty:UpdateDetector",
            "guardduty:DisassociateFromAdministratorAccount",
            "guardduty:DisassociateFromMasterAccount",
            "guardduty:DeleteMembers",
            "guardduty:DisassociateMembers",
            "guardduty:StopMonitoringMembers",
            "securityhub:DisableSecurityHub",
            "securityhub:DisassociateFromAdministratorAccount",
            "securityhub:DisassociateFromMasterAccount",
            "securityhub:DeleteMembers",
            "securityhub:DisassociateMembers",
            "securityhub:BatchDisableStandards",
            "config:StopConfigurationRecorder",
            "config:DeleteConfigurationRecorder",
            "config:DeleteDeliveryChannel",
            "access-analyzer:DeleteAnalyzer",
          ]
          Resource = "*"
        }, local.exempt_block)]
      }
    }
    "region-allowlist" = {
      enabled     = var.region_allowlist
      description = "Deny actions outside the allowed Regions except global services."
      document = {
        Version = "2012-10-17"
        Statement = [{
          Sid       = "DenyOutsideAllowedRegions"
          Effect    = "Deny"
          NotAction = local.global_service_actions
          Resource  = "*"
          Condition = merge({
            StringNotEquals = { "aws:RequestedRegion" = var.allowed_regions }
          }, local.exempt_condition)
        }]
      }
    }
    "deny-root-actions" = {
      enabled     = var.deny_root_actions
      description = "Deny all actions to the root user of member accounts."
      document = {
        Version = "2012-10-17"
        Statement = [{
          Sid      = "DenyRootUser"
          Effect   = "Deny"
          Action   = ["*"]
          Resource = "*"
          Condition = {
            ArnLike = { "aws:PrincipalArn" = ["arn:aws:iam::*:root"] }
          }
        }]
      }
    }
  }

  policies = var.create ? merge(
    {
      for k, v in local.builtin_documents : k => {
        description = v.description
        content     = jsonencode(v.document)
      } if v.enabled
    },
    { for k, v in var.custom_policies : k => { description = v.description, content = v.content } }
  ) : {}

  attachments = {
    for pair in setproduct(keys(local.policies), range(length(var.target_ids))) :
    "${pair[0]}/${pair[1]}" => { policy = pair[0], target_id = var.target_ids[pair[1]] }
  }
}

resource "aws_organizations_policy" "this" {
  for_each = local.policies

  name        = "${var.name_prefix}${each.key}"
  description = each.value.description
  type        = "SERVICE_CONTROL_POLICY"
  content     = each.value.content
  tags        = var.tags

  lifecycle {
    precondition {
      condition     = length(each.value.content) <= 5120
      error_message = "Policy ${each.key} is ${length(each.value.content)} characters; the SCP limit is 5120."
    }
  }
}

resource "aws_organizations_policy_attachment" "this" {
  for_each = local.attachments

  policy_id = aws_organizations_policy.this[each.value.policy].id
  target_id = each.value.target_id
}
