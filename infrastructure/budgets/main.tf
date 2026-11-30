/**
 * # Budgets Module
 *
 * Creates an organization-level monthly cost budget, optional per-account budgets and AWS Cost Anomaly Detection. Run it in the management account, where consolidated billing data lives.
 *
 * ## Budgets
 *
 * - One monthly `COST` budget for the whole organization. `limit_amount` is required and has no default; size it for your environment.
 * - `account_budgets` adds one monthly `COST` budget per entry, filtered by `LinkedAccount`.
 * - Every budget uses the same `notifications` (default: 80% ACTUAL and 100% FORECASTED). Each notification is sent to `subscriber_emails` and, when set, `sns_topic_arn`.
 * - At least one subscriber (email or SNS) is required when `notifications` is non-empty.
 *
 * ## Anomaly detection
 *
 * When `anomaly_detection_enabled` is true (default) the module creates a `DIMENSIONAL` anomaly monitor on `SERVICE` (unless `anomaly_monitor_arn` is set) and subscriptions that alert when the total anomaly impact is greater than or equal to `anomaly_threshold_usd` (required, no default).
 *
 * AWS allows exactly one AWS-services monitor per account (non-adjustable quota). Accounts that enabled Cost Explorer on or after 2023-03-27 already have an auto-created `Default-Services-Monitor`; for those, pass its ARN in `anomaly_monitor_arn` (`aws ce get-anomaly-monitors`) so the module reuses it instead of creating a second one. At least one subscriber (email or SNS) is required when anomaly detection is enabled.
 *
 * Cost Explorer allows the `IMMEDIATE` frequency only for SNS subscribers, and email subscribers only with `DAILY` or `WEEKLY`. The module therefore creates:
 *
 * - an `IMMEDIATE` subscription to `sns_topic_arn`, when set
 * - a `DAILY` subscription to `subscriber_emails`, when non-empty
 *
 * ## Prerequisites
 *
 * - The module does not create an SNS topic. The topic passed in `sns_topic_arn` must allow `budgets.amazonaws.com` and `costalerts.amazonaws.com` to publish.
 * - Cost Explorer must be enabled in the management account.
 */

locals {
  anomaly_enabled = var.create && var.anomaly_detection_enabled
  email_enabled   = length(var.subscriber_emails) > 0
  sns_enabled     = var.sns_topic_arn != null
  create_monitor  = local.anomaly_enabled && var.anomaly_monitor_arn == null
  monitor_arn     = var.anomaly_monitor_arn != null ? var.anomaly_monitor_arn : one(aws_ce_anomaly_monitor.this[*].arn)

  budgets = merge(
    { organization = { name = var.name, limit_amount = var.limit_amount, account_id = null } },
    { for k, v in var.account_budgets : k => { name = coalesce(v.name, "${var.name}-${k}"), limit_amount = v.limit_amount, account_id = v.account_id } }
  )
}

resource "aws_budgets_budget" "this" {
  for_each = var.create ? local.budgets : {}

  name         = each.value.name
  budget_type  = "COST"
  time_unit    = "MONTHLY"
  limit_amount = tostring(each.value.limit_amount)
  limit_unit   = var.limit_unit
  tags         = var.tags

  dynamic "cost_filter" {
    for_each = each.value.account_id == null ? [] : [each.value.account_id]

    content {
      name   = "LinkedAccount"
      values = [cost_filter.value]
    }
  }

  dynamic "notification" {
    for_each = var.notifications

    content {
      comparison_operator        = notification.value.comparison_operator
      threshold                  = notification.value.threshold
      threshold_type             = notification.value.threshold_type
      notification_type          = notification.value.notification_type
      subscriber_email_addresses = var.subscriber_emails
      subscriber_sns_topic_arns  = local.sns_enabled ? [var.sns_topic_arn] : []
    }
  }
}

resource "aws_ce_anomaly_monitor" "this" {
  count = local.create_monitor ? 1 : 0

  name              = "${var.name}-service"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"
  tags              = var.tags
}

resource "aws_ce_anomaly_subscription" "sns" {
  count = local.anomaly_enabled && local.sns_enabled ? 1 : 0

  name             = "${var.name}-sns"
  frequency        = "IMMEDIATE"
  monitor_arn_list = [local.monitor_arn]
  tags             = var.tags

  subscriber {
    type    = "SNS"
    address = var.sns_topic_arn
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}

resource "aws_ce_anomaly_subscription" "email" {
  count = local.anomaly_enabled && local.email_enabled ? 1 : 0

  name             = "${var.name}-email"
  frequency        = "DAILY"
  monitor_arn_list = [local.monitor_arn]
  tags             = var.tags

  dynamic "subscriber" {
    for_each = toset(var.subscriber_emails)

    content {
      type    = "EMAIL"
      address = subscriber.value
    }
  }

  threshold_expression {
    dimension {
      key           = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      match_options = ["GREATER_THAN_OR_EQUAL"]
      values        = [tostring(var.anomaly_threshold_usd)]
    }
  }
}
