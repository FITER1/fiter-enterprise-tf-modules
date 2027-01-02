output "service_name" {
  description = "ECS service name."
  value       = module.service.name
}

output "service_arn" {
  description = "ECS service ARN."
  value       = module.service.id
}

output "target_group_arn" {
  description = "Target group ARN."
  value       = aws_lb_target_group.this.arn
}

output "target_group_arn_suffix" {
  description = "Target group ARN suffix (CloudWatch TargetGroup dimension)."
  value       = aws_lb_target_group.this.arn_suffix
}

output "task_security_group_id" {
  description = "Task security group ID."
  value       = aws_security_group.tasks.id
}

output "task_role_arn" {
  description = "Task role ARN."
  value       = module.service.tasks_iam_role_arn
}

output "task_role_name" {
  description = "Task role name."
  value       = module.service.tasks_iam_role_name
}

output "log_group_name" {
  description = "CloudWatch log group name."
  value       = aws_cloudwatch_log_group.this.name
}

output "alarm_arns" {
  description = "ARNs of every CloudWatch metric alarm created by this module (empty when alarm_actions is empty)."
  value = concat(
    aws_cloudwatch_metric_alarm.no_healthy_hosts[*].arn,
    aws_cloudwatch_metric_alarm.unhealthy_hosts[*].arn,
    aws_cloudwatch_metric_alarm.target_5xx[*].arn,
    [for key in sort(keys(aws_cloudwatch_metric_alarm.service)) : aws_cloudwatch_metric_alarm.service[key].arn],
  )
}
