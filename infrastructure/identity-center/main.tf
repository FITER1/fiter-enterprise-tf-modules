/**
 * # Identity Center Module
 *
 * Manages IAM Identity Center permission sets, account assignments and, in `builtin` mode, groups, users and group memberships. Run it in the management account, or in the Identity Center delegated administrator account. A delegated administrator cannot modify permission sets that were provisioned from the management account.
 *
 * `create = false` plans nothing.
 *
 * ## Console-only prerequisites
 *
 * The aws provider has no resource that creates an organization instance, and `sso-admin CreateInstance` rejects the management account (it only creates account instances). The instance is therefore read with `aws_ssoadmin_instances` and is never created here. Before the first apply, an operator must in the console:
 *
 * - enable IAM Identity Center with an organization instance in the management account. The region and the KMS key are fixed when it is enabled.
 * - optionally register a delegated administrator account for Identity Center.
 * - for `identity_source = "external"`, connect the external identity provider and set up SCIM provisioning.
 * - require MFA. MFA enforcement is an instance setting configured in the console (Settings, Authentication, Multi-factor authentication) and is not managed here. Prefer phishing-resistant methods.
 *
 * If no instance is visible in the provider region the plan fails with a postcondition on `aws_ssoadmin_instances`. Set `expected_region` to the region the instance was enabled in to fail early when the provider points elsewhere.
 *
 * ## Identity sources
 *
 * - `builtin` (default): `groups` create `aws_identitystore_group`, `users` create `aws_identitystore_user` and `group_memberships` create `aws_identitystore_group_membership`. There are no default users or groups; supply every identity through the inputs.
 * - `external`: no `aws_identitystore_user`, `aws_identitystore_group` or `aws_identitystore_group_membership` resources are planned. Each entry in `groups` is resolved by `display_name` with `data.aws_identitystore_group`. The lookups fail at plan time until the identity provider SCIM sync has created the groups. `users` and `group_memberships` must be empty.
 *
 * ## Permission sets
 *
 * `permission_sets` defaults to three sets. Callers should override it to fit their accounts; a supplied map replaces the defaults entirely.
 *
 * | Name | Session | Managed policies |
 * | --- | --- | --- |
 * | `governance` | `PT1H` | `AWSOrganizationsFullAccess`, `job-function/Billing`, `AWSCloudTrail_ReadOnlyAccess` |
 * | `production-admin` | `PT1H` | `AdministratorAccess` |
 * | `development-admin` | `PT4H` | `AdministratorAccess` |
 *
 * Each set can also carry an `inline_policy` JSON document and `customer_managed_policies` (name and optional path, which must exist in every assigned account).
 *
 * ## Account assignments
 *
 * `account_assignments` assigns a group (key of `groups`) a permission set (key of `permission_sets`) in an account. No assignments are created by default. AWS guidance is to avoid assigning access in the management account beyond what governance needs.
 */

locals {
  instance_arn      = var.create ? tolist(data.aws_ssoadmin_instances.this[0].arns)[0] : null
  identity_store_id = var.create ? tolist(data.aws_ssoadmin_instances.this[0].identity_store_ids)[0] : null

  builtin  = var.create && var.identity_source == "builtin"
  external = var.create && var.identity_source == "external"

  group_ids = merge(
    { for k, g in aws_identitystore_group.this : k => g.group_id },
    { for k, g in data.aws_identitystore_group.external : k => g.group_id },
  )

  managed_policy_attachments = var.create ? merge([
    for ps_key, ps in var.permission_sets : {
      for arn in ps.managed_policy_arns : "${ps_key}|${arn}" => { permission_set = ps_key, arn = arn }
    }
  ]...) : {}

  customer_managed_attachments = var.create ? merge([
    for ps_key, ps in var.permission_sets : {
      for p in ps.customer_managed_policies : "${ps_key}|${p.path}${p.name}" => { permission_set = ps_key, name = p.name, path = p.path }
    }
  ]...) : {}

  inline_policies = { for k, ps in var.permission_sets : k => ps.inline_policy if var.create && ps.inline_policy != null }

  memberships = { for m in var.group_memberships : "${m.user}|${m.group}" => m if local.builtin }

  assignments = {
    for a in var.account_assignments : "${a.group}|${a.permission_set}|${a.account_id}" => a if var.create
  }
}

data "aws_region" "current" {
  count = var.create ? 1 : 0
}

data "aws_ssoadmin_instances" "this" {
  count = var.create ? 1 : 0

  lifecycle {
    postcondition {
      condition     = length(self.arns) > 0
      error_message = "No IAM Identity Center instance was found. Enable the organization instance in the management account console first (the instance cannot be created with Terraform), in the region this provider targets."
    }

    postcondition {
      condition     = var.expected_region == null || var.expected_region == data.aws_region.current[0].region
      error_message = "The provider region does not match expected_region. IAM Identity Center is regional; point the provider at the region the instance was enabled in."
    }
  }
}

resource "aws_identitystore_group" "this" {
  for_each = local.builtin ? var.groups : {}

  identity_store_id = local.identity_store_id
  display_name      = each.value.display_name
  description       = each.value.description
}

data "aws_identitystore_group" "external" {
  for_each = local.external ? var.groups : {}

  identity_store_id = local.identity_store_id

  alternate_identifier {
    unique_attribute {
      attribute_path  = "DisplayName"
      attribute_value = each.value.display_name
    }
  }
}

resource "aws_identitystore_user" "this" {
  for_each = local.builtin ? var.users : {}

  identity_store_id = local.identity_store_id
  user_name         = each.value.user_name
  display_name      = each.value.display_name

  name {
    given_name  = each.value.given_name
    family_name = each.value.family_name
  }

  emails {
    value   = each.value.email
    primary = true
  }
}

resource "aws_identitystore_group_membership" "this" {
  for_each = local.memberships

  identity_store_id = local.identity_store_id
  group_id          = aws_identitystore_group.this[each.value.group].group_id
  member_id         = aws_identitystore_user.this[each.value.user].user_id
}

resource "aws_ssoadmin_permission_set" "this" {
  for_each = var.create ? var.permission_sets : {}

  name             = each.key
  description      = each.value.description
  instance_arn     = local.instance_arn
  session_duration = each.value.session_duration
  tags             = var.tags
}

resource "aws_ssoadmin_managed_policy_attachment" "this" {
  for_each = local.managed_policy_attachments

  instance_arn       = local.instance_arn
  managed_policy_arn = each.value.arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
}

resource "aws_ssoadmin_customer_managed_policy_attachment" "this" {
  for_each = local.customer_managed_attachments

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn

  customer_managed_policy_reference {
    name = each.value.name
    path = each.value.path
  }
}

resource "aws_ssoadmin_permission_set_inline_policy" "this" {
  for_each = local.inline_policies

  instance_arn       = local.instance_arn
  inline_policy      = each.value
  permission_set_arn = aws_ssoadmin_permission_set.this[each.key].arn
}

resource "aws_ssoadmin_account_assignment" "this" {
  for_each = local.assignments

  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this[each.value.permission_set].arn
  principal_id       = local.group_ids[each.value.group]
  principal_type     = "GROUP"
  target_id          = each.value.account_id
  target_type        = "AWS_ACCOUNT"

  depends_on = [
    aws_ssoadmin_managed_policy_attachment.this,
    aws_ssoadmin_customer_managed_policy_attachment.this,
    aws_ssoadmin_permission_set_inline_policy.this,
  ]
}
