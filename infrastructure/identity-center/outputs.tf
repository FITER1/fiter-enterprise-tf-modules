output "instance_arn" {
  description = "ARN of the IAM Identity Center instance read from aws_ssoadmin_instances. Null when create is false."
  value       = local.instance_arn
}

output "identity_store_id" {
  description = "ID of the identity store attached to the instance. Null when create is false."
  value       = local.identity_store_id
}

output "group_ids" {
  description = "Map of groups key to identity store group ID (created in builtin mode, looked up by display name in external mode)."
  value       = local.group_ids
}

output "permission_set_arns" {
  description = "Map of permission set name to permission set ARN."
  value       = { for k, ps in aws_ssoadmin_permission_set.this : k => ps.arn }
}
