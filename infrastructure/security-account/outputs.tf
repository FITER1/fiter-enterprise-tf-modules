output "config_recorder_name" {
  description = "Name of the Config recorder, or null when it is not created."
  value       = one(aws_config_configuration_recorder.this[*].name)
}

output "config_delivery_channel_name" {
  description = "Name of the Config delivery channel, or null when it is not created."
  value       = one(aws_config_delivery_channel.this[*].name)
}

output "guardduty_detector_id" {
  description = "GuardDuty detector ID. Null unless mode is account and enable_guardduty is true."
  value       = one(aws_guardduty_detector.this[*].id)
}

output "securityhub_account_id" {
  description = "Security Hub account ID. Null unless mode is account and enable_securityhub is true."
  value       = one(aws_securityhub_account.this[*].id)
}

output "access_analyzer_arn" {
  description = "Access Analyzer ARN. Null unless mode is account and enable_access_analyzer is true."
  value       = one(aws_accessanalyzer_analyzer.this[*].arn)
}
