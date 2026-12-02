output "policy_ids" {
  description = "Map of policy name to policy ID. Empty when create is false."
  value       = { for k, v in aws_organizations_policy.this : k => v.id }
}

output "policy_arns" {
  description = "Map of policy name to policy ARN. Empty when create is false."
  value       = { for k, v in aws_organizations_policy.this : k => v.arn }
}

output "attachment_count" {
  description = "Number of policy attachments (policies times targets)."
  value       = length(aws_organizations_policy_attachment.this)
}
