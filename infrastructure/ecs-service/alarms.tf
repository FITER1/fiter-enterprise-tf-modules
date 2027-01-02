locals {
  alarms_enabled = length(var.alarm_actions) > 0

  alarm_load_balancer = join("/", slice(split("/", var.alb_listener_arn), 1, 4)) # listener ARN ends app/NAME/ID/LISTENER_ID
  alarm_cluster_name  = element(split("/", var.cluster_arn), length(split("/", var.cluster_arn)) - 1)
}

resource "aws_cloudwatch_metric_alarm" "no_healthy_hosts" {
  count = local.alarms_enabled ? 1 : 0

  alarm_name          = "${var.name}-no-healthy-hosts"
  alarm_description   = "Target group for ${var.name} has no healthy targets"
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
    LoadBalancer = local.alarm_load_balancer
    TargetGroup  = aws_lb_target_group.this.arn_suffix
  }

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "unhealthy_hosts" {
  count = local.alarms_enabled ? 1 : 0

  alarm_name          = "${var.name}-unhealthy-hosts"
  alarm_description   = "Target group for ${var.name} has unhealthy targets"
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
    LoadBalancer = local.alarm_load_balancer
    TargetGroup  = aws_lb_target_group.this.arn_suffix
  }

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "target_5xx" {
  count = local.alarms_enabled ? 1 : 0

  alarm_name          = "${var.name}-target-5xx"
  alarm_description   = "Target 5xx responses for ${var.name} above ${var.alarm_alb_5xx_threshold}"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  statistic           = "Sum"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  datapoints_to_alarm = min(var.alarm_5xx_datapoints_to_alarm, var.alarm_evaluation_periods)
  threshold           = var.alarm_alb_5xx_threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    LoadBalancer = local.alarm_load_balancer
    TargetGroup  = aws_lb_target_group.this.arn_suffix
  }

  tags = var.tags
}

resource "aws_cloudwatch_metric_alarm" "service" {
  for_each = local.alarms_enabled ? {
    cpu    = { metric = "CPUUtilization", threshold = var.alarm_cpu_threshold }
    memory = { metric = "MemoryUtilization", threshold = var.alarm_memory_threshold }
  } : {}

  alarm_name          = "${var.name}-${each.key}"
  alarm_description   = "${var.name} ${each.key} above ${each.value.threshold}%"
  namespace           = "AWS/ECS"
  metric_name         = each.value.metric
  statistic           = "Average"
  period              = 60
  evaluation_periods  = var.alarm_evaluation_periods
  threshold           = each.value.threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = var.alarm_actions

  dimensions = {
    ClusterName = local.alarm_cluster_name
    ServiceName = var.name
  }

  tags = var.tags
}
