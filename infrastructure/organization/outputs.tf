output "organization_id" {
  description = "Organization ID. Null when create is false."
  value       = local.org_id
}

output "root_id" {
  description = "Organization root ID. Null when create is false."
  value       = local.root_id
}

output "management_account_id" {
  description = "Management account ID. Null when create is false."
  value       = local.mgmt_id
}

output "workloads_ou_id" {
  description = "Workloads OU ID. Null when create is false."
  value       = local.ou_id
}

output "account_ids" {
  description = "Member account IDs keyed by `member_accounts` key (create mode) or the `account_ids` input (reference mode)."
  value       = local.create_org ? { for k, a in aws_organizations_account.member : k => a.id } : (local.reference_org ? var.account_ids : {})
}
