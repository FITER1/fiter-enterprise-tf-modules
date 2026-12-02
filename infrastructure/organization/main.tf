/**
 * # Organization Module
 *
 * Creates or references an AWS Organization for the landing zone. Run it in the management account.
 *
 * ## Modes
 *
 * - `create`: manages the organization (all features, `SERVICE_CONTROL_POLICY` enabled, trusted access for cloudtrail, guardduty, securityhub, config, sso and access-analyzer plus `extra_service_access_principals`), the Workloads OU and the member accounts in `member_accounts`.
 * - `reference`: manages no `aws_organizations_*` resources. Reads the organization and the Workloads OU through data sources and takes account IDs from `account_ids`.
 *
 * Outputs have the same shape in both modes. `create = false` plans nothing.
 *
 * ## Reference mode prerequisites
 *
 * Reference mode cannot enable anything. The existing organization must already have:
 *
 * - all features enabled
 * - the `SERVICE_CONTROL_POLICY` policy type enabled on the root
 * - trusted service access for every principal in `service_access_principals` and `extra_service_access_principals`
 * - an OU named `workloads_ou_name` directly under the root (or under `workloads_ou_parent_id`)
 *
 * A missing principal or policy type, or an `account_ids` value that is not an account in the organization, fails the plan with a postcondition on the organization data source.
 *
 * ## Account removal
 *
 * Member accounts are created with `close_on_deletion = false` and `prevent_destroy`. Removing an entry from `member_accounts` fails the plan; drop the account from state (`terraform state rm`) and remove it from the organization out of band. The account is not closed and stays billable until it is closed manually.
 *
 * `role_name`, `iam_user_access_to_billing` and `email` are ignored after creation.
 *
 * The organization, OU and accounts have `prevent_destroy`: moving a managed org to reference mode, or to `create = false`, needs `terraform state rm` first.
*/

locals {
  create_org          = var.create && var.mode == "create"
  reference_org       = var.create && var.mode == "reference"
  required_principals = distinct(concat(var.service_access_principals, var.extra_service_access_principals))

  org_id  = one(concat(aws_organizations_organization.this[*].id, data.aws_organizations_organization.this[*].id))
  root_id = one(concat(aws_organizations_organization.this[*].roots[0].id, data.aws_organizations_organization.this[*].roots[0].id))
  mgmt_id = one(concat(aws_organizations_organization.this[*].master_account_id, data.aws_organizations_organization.this[*].master_account_id))
  ou_id   = one(concat(aws_organizations_organizational_unit.workloads[*].id, data.aws_organizations_organizational_unit.workloads[*].id))
}

resource "aws_organizations_organization" "this" {
  count = local.create_org ? 1 : 0

  feature_set                   = "ALL"
  enabled_policy_types          = distinct(concat(["SERVICE_CONTROL_POLICY"], var.extra_enabled_policy_types))
  aws_service_access_principals = local.required_principals

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_organizations_organizational_unit" "workloads" {
  count = local.create_org ? 1 : 0

  name      = var.workloads_ou_name
  parent_id = aws_organizations_organization.this[0].roots[0].id
  tags      = var.tags

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_organizations_account" "member" {
  for_each = local.create_org ? var.member_accounts : {}

  name                       = each.value.name
  email                      = each.value.email
  parent_id                  = coalesce(each.value.parent_id, aws_organizations_organizational_unit.workloads[0].id)
  close_on_deletion          = false
  iam_user_access_to_billing = "DENY"
  tags                       = var.tags

  lifecycle {
    prevent_destroy = true
    ignore_changes  = [role_name, iam_user_access_to_billing, email]
  }
}

data "aws_organizations_organization" "this" {
  count = local.reference_org ? 1 : 0

  lifecycle {
    postcondition {
      condition     = alltrue([for p in local.required_principals : contains(self.aws_service_access_principals, p)])
      error_message = "Organization is missing trusted service access for: ${join(", ", [for p in local.required_principals : p if !contains(self.aws_service_access_principals, p)])}."
    }

    postcondition {
      condition     = contains(self.enabled_policy_types, "SERVICE_CONTROL_POLICY")
      error_message = "Organization root does not have the SERVICE_CONTROL_POLICY policy type enabled."
    }

    postcondition {
      condition     = self.feature_set == "ALL"
      error_message = "Organization does not have all features enabled."
    }

    postcondition {
      condition     = alltrue([for id in values(var.account_ids) : contains(self.accounts[*].id, id)])
      error_message = "account_ids not in the organization: ${join(", ", [for k, id in var.account_ids : "${k}=${id}" if !contains(self.accounts[*].id, id)])}."
    }
  }
}

data "aws_organizations_organizational_unit" "workloads" {
  count = local.reference_org ? 1 : 0

  name      = var.workloads_ou_name
  parent_id = coalesce(var.workloads_ou_parent_id, data.aws_organizations_organization.this[0].roots[0].id)
}
