output "admin_account_id" {
  description = "Delegated administrator account ID in effect."
  value       = var.create ? local.admin_account_id : null
}

output "guardduty_detector_id" {
  description = "GuardDuty detector ID in the admin account."
  value       = try(aws_guardduty_detector.this[0].id, null)
}

output "securityhub_configuration_policy_id" {
  description = "ID of the Security Hub FSBP configuration policy."
  value       = try(aws_securityhub_configuration_policy.fsbp[0].id, null)
}

output "securityhub_finding_aggregator_arn" {
  description = "ARN of the Security Hub finding aggregator."
  value       = try(aws_securityhub_finding_aggregator.this[0].id, null)
}

output "access_analyzer_arn" {
  description = "ARN of the ORGANIZATION Access Analyzer."
  value       = try(aws_accessanalyzer_analyzer.this[0].arn, null)
}
