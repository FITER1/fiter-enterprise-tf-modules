output "vpc_id" {
  description = "VPC ID in use."
  value       = var.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnet IDs used by the ALB."
  value       = var.public_subnet_ids
}

output "private_subnet_ids" {
  description = "Private subnet IDs used by ECS tasks."
  value       = var.private_subnet_ids
}

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer."
  value       = module.alb.dns_name
}

output "alb_listener_arn" {
  description = "ARN of the primary ALB listener."
  value       = module.alb.listeners["main"].arn
}

output "alb_listener_port" {
  description = "Port of the primary ALB listener."
  value       = local.listener_port
}

output "container_port" {
  description = "Container port used by the services."
  value       = var.container_port
}

output "target_group_arns" {
  description = "Target group ARNs keyed by service type (reader and batch only when enabled)."
  value       = { for key, tg in module.alb.target_groups : key => tg.arn }
}

output "alb_arn_suffix" {
  description = "ARN suffix of the Application Load Balancer (CloudWatch LoadBalancer dimension)."
  value       = module.alb.arn_suffix
}

output "target_group_arn_suffixes" {
  description = "Target group ARN suffixes (CloudWatch TargetGroup dimension) keyed by service type (reader and batch only when enabled)."
  value       = { for key, tg in module.alb.target_groups : key => tg.arn_suffix }
}

output "tasks_security_group_id" {
  description = "Security group ID for ECS tasks."
  value       = module.tasks_sg.security_group_id
}

output "alb_security_group_id" {
  description = "Security group ID for the ALB."
  value       = module.alb_sg.security_group_id
}

output "ecs_cluster_arn" {
  description = "ECS cluster ARN."
  value       = var.ecs_cluster_arn
}

output "ecs_service_arns" {
  description = "ECS service ARNs keyed by service name."
  value       = { for key, service in module.ecs_services : key => service.id }
}

output "service_target_group_arn_suffixes" {
  description = "Target group ARN suffix per ECS service, keyed like ecs_service_arns (null for services without a target group, such as batch_worker when batch_manager is enabled)."
  value       = { for key, service in module.ecs_services : key => local.services[key].attach_lb ? module.alb.target_groups[local.services[key].target_group].arn_suffix : null }
}

output "service_desired_counts" {
  description = "Desired counts for ECS services keyed by service name."
  value       = { for key, service in local.services : key => service.desired_count }
}

output "migration_task_definition_arn" {
  description = "ARN of the one-off migration task definition (null when migration is disabled)."
  value       = one(aws_ecs_task_definition.migration[*].arn)
}

output "migration_run_command" {
  description = "AWS CLI command to run the one-off migration task (null when migration is disabled)."
  value = local.migration_enabled ? join(" ", [
    "aws ecs run-task",
    "--cluster ${var.ecs_cluster_arn}",
    "--task-definition ${aws_ecs_task_definition.migration[0].arn}",
    "--launch-type FARGATE",
    "--network-configuration \"awsvpcConfiguration={subnets=[${join(",", var.private_subnet_ids)}],securityGroups=[${module.tasks_sg.security_group_id}],assignPublicIp=${var.assign_public_ip ? "ENABLED" : "DISABLED"}}\"",
  ]) : null
}

output "alarm_arns" {
  description = "ARNs of every CloudWatch metric alarm created by this module (empty when alarm_actions is empty)."
  value = concat(
    [for key in sort(keys(aws_cloudwatch_metric_alarm.alb_5xx)) : aws_cloudwatch_metric_alarm.alb_5xx[key].arn],
    [for key in sort(keys(aws_cloudwatch_metric_alarm.unhealthy_hosts)) : aws_cloudwatch_metric_alarm.unhealthy_hosts[key].arn],
    [for key in sort(keys(aws_cloudwatch_metric_alarm.healthy_hosts)) : aws_cloudwatch_metric_alarm.healthy_hosts[key].arn],
    [for key in sort(keys(aws_cloudwatch_metric_alarm.service)) : aws_cloudwatch_metric_alarm.service[key].arn],
  )
}
