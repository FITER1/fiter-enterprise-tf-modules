locals {
  region = var.aws_region
  alb    = var.alb_arn_suffix
  ns     = coalesce(var.app_metrics_namespace, "unset")

  header = { for k, v in {
    alb    = "## ALB"
    aurora = "## Aurora"
    alarms = "## Alarm status"
    webapp = "## Webapp"
    jvm    = "## JVM and Hikari"
    } : k => {
    type       = "text"
    width      = 24
    height     = 1
    properties = { markdown = v }
  } }

  alb_widgets = [
    {
      type  = "metric"
      width = 6
      properties = {
        title   = "ALB requests"
        region  = local.region
        view    = "timeSeries"
        stat    = "Sum"
        period  = 300
        metrics = [["AWS/ApplicationELB", "RequestCount", "LoadBalancer", local.alb]]
      }
    },
    {
      type  = "metric"
      width = 6
      properties = {
        title  = "ALB target response time"
        region = local.region
        view   = "timeSeries"
        period = 300
        metrics = [
          ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", local.alb, { stat = "p95", label = "p95" }],
          ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", local.alb, { stat = "p99", label = "p99" }],
        ]
      }
    },
    {
      type  = "metric"
      width = 6
      properties = {
        title  = "ALB 4xx and 5xx"
        region = local.region
        view   = "timeSeries"
        stat   = "Sum"
        period = 300
        metrics = [
          ["AWS/ApplicationELB", "HTTPCode_ELB_4XX_Count", "LoadBalancer", local.alb],
          ["AWS/ApplicationELB", "HTTPCode_ELB_5XX_Count", "LoadBalancer", local.alb],
        ]
      }
    },
    {
      type  = "metric"
      width = 6
      properties = {
        title   = "Target 5xx"
        region  = local.region
        view    = "timeSeries"
        stat    = "Sum"
        period  = 300
        metrics = [["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", local.alb]]
      }
    },
  ]

  service_entries = merge(
    { for k, s in var.services : "service-${k}" => merge(s, { title = "## Service: ${k}" }) },
    var.webapp == null ? {} : { webapp = merge(var.webapp, { title = "## Webapp" }) },
  )

  service_widgets = { for k, s in local.service_entries : k => concat([
    {
      type       = "text"
      width      = 24
      height     = 1
      properties = { markdown = s.title }
    },
    {
      type  = "metric"
      width = 8
      properties = {
        title  = "${s.service_name} CPU and memory utilization"
        region = local.region
        view   = "timeSeries"
        stat   = "Average"
        period = 300
        metrics = [
          ["AWS/ECS", "CPUUtilization", "ClusterName", var.cluster_name, "ServiceName", s.service_name],
          ["AWS/ECS", "MemoryUtilization", "ClusterName", var.cluster_name, "ServiceName", s.service_name],
        ]
      }
    },
    {
      type  = "metric"
      width = 8
      properties = {
        title  = "${s.service_name} running vs desired tasks"
        region = local.region
        view   = "timeSeries"
        stat   = "Average"
        period = 60
        metrics = [
          ["ECS/ContainerInsights", "RunningTaskCount", "ClusterName", var.cluster_name, "ServiceName", s.service_name],
          ["ECS/ContainerInsights", "DesiredTaskCount", "ClusterName", var.cluster_name, "ServiceName", s.service_name],
        ]
      }
    },
    ],
    s.target_group_arn_suffix == null ? [] : [
      {
        type  = "metric"
        width = 8
        properties = {
          title  = "${s.service_name} healthy and unhealthy hosts"
          region = local.region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "HealthyHostCount", "TargetGroup", s.target_group_arn_suffix, "LoadBalancer", local.alb],
            ["AWS/ApplicationELB", "UnHealthyHostCount", "TargetGroup", s.target_group_arn_suffix, "LoadBalancer", local.alb],
          ]
        }
      },
    ],
  ) }

  aurora_widgets = [
    for m in [
      { title = "Aurora CPU", metric = "CPUUtilization", stat = "Average" },
      { title = "Aurora connections", metric = "DatabaseConnections", stat = "Average" },
      { title = "Aurora freeable memory", metric = "FreeableMemory", stat = "Average" },
      { title = "Aurora commit latency", metric = "CommitLatency", stat = "Average" },
      ] : {
      type  = "metric"
      width = 6
      properties = {
        title   = m.title
        region  = local.region
        view    = "timeSeries"
        stat    = m.stat
        period  = 300
        metrics = [["AWS/RDS", m.metric, "DBClusterIdentifier", var.db_cluster_identifier]]
      }
    }
  ]

  alarm_widgets = concat(
    length(var.alarm_arns) > 0 ? [{
      type   = "alarm"
      width  = 24
      height = 4
      properties = {
        title  = "Alarm status"
        alarms = var.alarm_arns
      }
    }] : [],
    length(var.alarm_arns) == 0 ? [{
      type   = "text"
      width  = 24
      height = 2
      properties = {
        markdown = "No alarms are configured."
      }
    }] : [],
  )

  jvm_widgets = [
    for w in [
      {
        title = "JVM memory used by area"
        exprs = [["SEARCH('{${local.ns},service,area} MetricName=\"jvm_memory_used_bytes\"', 'Average', 300)", "m1"]]
      },
      {
        title = "JVM GC pause (average and max)"
        exprs = [
          ["SEARCH('{${local.ns},service,gc} MetricName=\"jvm_gc_pause_seconds\"', 'Average', 300)", "g1"],
          ["SEARCH('{${local.ns},service,gc} MetricName=\"jvm_gc_pause_seconds_max\"', 'Maximum', 300)", "g2"],
        ]
      },
      {
        title = "JVM live threads"
        exprs = [["SEARCH('{${local.ns},service} MetricName=\"jvm_threads_live_threads\"', 'Average', 300)", "t1"]]
      },
      {
        title = "Process CPU usage"
        exprs = [["SEARCH('{${local.ns},service} MetricName=\"process_cpu_usage\"', 'Average', 300)", "c1"]]
      },
      {
        title = "Hikari active connections"
        exprs = [["SEARCH('{${local.ns},service,pool} hikaricp_connections_active', 'Average', 300)", "h1"]]
      },
      {
        title = "Hikari pending connections and timeouts"
        exprs = [
          ["SEARCH('{${local.ns},service,pool} hikaricp_connections_pending', 'Average', 300)", "h2"],
          ["SEARCH('{${local.ns},service,pool} hikaricp_connections_timeout_total', 'Maximum', 300)", "h3"],
        ]
      },
      {
        title = "HTTP requests by outcome and status"
        exprs = [["SEARCH('{${local.ns},service,outcome,status} MetricName=\"http_server_requests_seconds\"', 'SampleCount', 300)", "r1"]]
      },
      {
        title = "HTTP average latency (Sum / SampleCount)"
        exprs = [["SEARCH('{${local.ns},service,outcome,status} MetricName=\"http_server_requests_seconds\"', 'Average', 300)", "l1"]]
      },
      {
        title = "HTTP max latency"
        exprs = [["SEARCH('{${local.ns},service,outcome,status} MetricName=\"http_server_requests_seconds_max\"', 'Maximum', 300)", "l2"]]
      },
      ] : {
      type  = "metric"
      width = 8
      properties = {
        title   = w.title
        region  = local.region
        view    = "timeSeries"
        period  = 300
        metrics = [for e in w.exprs : [{ expression = e[0], id = e[1] }]]
      }
    }
  ]

  widgets = concat(
    [local.header.alb],
    local.alb_widgets,
    flatten([for k in sort(keys(local.service_widgets)) : local.service_widgets[k]]),
    [local.header.aurora],
    local.aurora_widgets,
    [local.header.alarms],
    local.alarm_widgets,
    [for w in concat([local.header.jvm], local.jvm_widgets) : w if var.app_metrics_namespace != null],
  )
}
