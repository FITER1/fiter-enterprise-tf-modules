/**
 * # cloudwatch-dashboard
 *
 * A CloudWatch dashboard for a Fineract ECS deployment: ALB, per-service ECS and target group health, Aurora, alarm status, an optional webapp row and an optional JVM and Hikari row fed by the `fineract-ecs` app metrics (`enable_app_metrics`).
 *
 * The JVM and Hikari row uses CloudWatch `SEARCH` expressions over the `service` dimension, so label values such as `area`, `gc`, `pool` and `status` are not hardcoded. Latency is the `Average` of the EMF summary (Sum divided by SampleCount) plus the `_max` series; the collector exports no percentiles.
 */

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.name
  dashboard_body = jsonencode({ widgets = local.widgets })
}
