output "budget_names" {
  description = "Map of budget key to budget name. The organization budget has the key `organization`."
  value       = { for k, v in aws_budgets_budget.this : k => v.name }
}

output "budget_ids" {
  description = "Map of budget key to budget ID. The organization budget has the key `organization`."
  value       = { for k, v in aws_budgets_budget.this : k => v.id }
}

output "anomaly_monitor_arn" {
  description = "Effective anomaly monitor ARN: `anomaly_monitor_arn` when set, else the monitor the module creates, or null when anomaly detection is off."
  value       = local.anomaly_enabled ? local.monitor_arn : null
}

output "anomaly_subscription_arns" {
  description = "Map of anomaly subscription ARNs keyed by `sns` and `email`; only the created subscriptions are present."
  value = merge(
    { for s in aws_ce_anomaly_subscription.sns : "sns" => s.arn },
    { for s in aws_ce_anomaly_subscription.email : "email" => s.arn }
  )
}
