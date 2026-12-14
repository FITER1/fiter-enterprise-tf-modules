locals {
  alarms_enabled = length(var.alarm_actions) > 0

  alarm_cluster_name = element(split("/", var.ecs_cluster_arn), length(split("/", var.ecs_cluster_arn)) - 1)

  alarm_target_groups = local.alarms_enabled ? toset(concat(
    ["writer"],
    local.reader_enabled ? ["reader"] : [],
    local.job_enabled ? ["batch"] : []
  )) : toset([])

  alarm_healthy_target_groups = toset([
    for tg in local.alarm_target_groups : tg
    if tg != "reader" || (local.services.reader.autoscaling_enabled ? local.services.reader.autoscaling_min : local.services.reader.desired_count) > 0
  ])

  alarm_services = local.alarms_enabled ? toset([
    for service, config in local.services : service if config.enabled && service != "migration"
  ]) : toset([])

  alarm_alb_5xx = local.alarms_enabled ? {
    elb    = "HTTPCode_ELB_5XX_Count"
    target = "HTTPCode_Target_5XX_Count"
  } : {}

  alarm_service_metrics = local.alarms_enabled ? {
    cpu    = { metric = "CPUUtilization", threshold = var.alarm_cpu_threshold }
    memory = { metric = "MemoryUtilization", threshold = var.alarm_memory_threshold }
  } : {}
}

resource "aws_cloudwatch_metric_alarm" "alb_5xx" {
  for_each = local.alarm_alb_5xx

  alarm_name          = "${var.name}-alb-${each.key}-5xx"
  alarm_description   = "ALB ${each.value} above ${var.alarm_alb_5xx_threshold}"
  namespace           = "AWS/ApplicationELB"
  metric_name         = each.value
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  datapoints_to_alarm = min(var.alarm_5xx_datapoints_to_alarm, var.alarm_evaluation_periods)
  threshold           = var.alarm_alb_5xx_threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = module.alb.arn_suffix
  }

  tags = local.tags
}

resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  for_each = local.alarm_target_groups

  alarm_name          = "${var.name}-${each.key}-unhealthy-hosts"
  alarm_description   = "Target group ${each.key} has unhealthy targets"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "UnHealthyHostCount"
  statistic           = "Maximum"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = module.alb.arn_suffix
    TargetGroup  = module.alb.target_groups[each.key].arn_suffix
  }

  tags = local.tags
}

resource "aws_cloudwatch_metric_alarm" "healthy_hosts" {
  for_each = local.alarm_healthy_target_groups

  alarm_name          = "${var.name}-${each.key}-no-healthy-hosts"
  alarm_description   = "Target group ${each.key} has no healthy targets"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HealthyHostCount"
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  threshold           = 1
  comparison_operator = "LessThanThreshold"
  treat_missing_data  = "breaching" # HealthyHostCount has no datapoints when no target is registered, so missing data must alarm
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = module.alb.arn_suffix
    TargetGroup  = module.alb.target_groups[each.key].arn_suffix
  }

  tags = local.tags
}

resource "aws_cloudwatch_metric_alarm" "service" {
  for_each = {
    for pair in setproduct(local.alarm_services, keys(local.alarm_service_metrics)) :
    "${pair[0]}-${pair[1]}" => { service = pair[0], kind = pair[1] }
  }

  alarm_name          = "${var.name}-${each.value.service}-${each.value.kind}"
  alarm_description   = "${var.name}-${each.value.service} ${each.value.kind} above ${local.alarm_service_metrics[each.value.kind].threshold}%"
  namespace           = "AWS/ECS"
  metric_name         = local.alarm_service_metrics[each.value.kind].metric
  statistic           = "Average"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  threshold           = local.alarm_service_metrics[each.value.kind].threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    ClusterName = local.alarm_cluster_name
    ServiceName = "${var.name}-${each.value.service}"
  }

  tags = local.tags
}
