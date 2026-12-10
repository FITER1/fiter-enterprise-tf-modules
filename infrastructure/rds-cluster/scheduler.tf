locals {
  scheduler_enabled = var.enable_scheduler && length(var.cron_schedules) > 0

  cron_actions = {
    start = "startDBCluster"
    stop  = "stopDBCluster"
  }
}

data "aws_iam_policy_document" "scheduler" {
  count = local.scheduler_enabled ? 1 : 0

  lifecycle {
    precondition {
      condition     = length("RDSSchedulerRole${title(var.db_identifier)}-role") <= 64
      error_message = "Scheduler role name exceeds 64 characters; db_identifier must be 43 characters or fewer"
    }
  }

  statement {
    sid       = "StartStopCluster"
    effect    = "Allow"
    actions   = ["rds:StartDBCluster", "rds:StopDBCluster"]
    resources = [module.aurora.cluster_arn]
  }
}

module "eventbridge_scheduler_role" {
  count  = local.scheduler_enabled ? 1 : 0
  source = "../generic_iam_role"

  create_policy         = true
  principal_type        = "Service"
  principal_identifiers = ["scheduler.amazonaws.com"]
  role_name             = "RDSSchedulerRole${title(var.db_identifier)}"
  role_policy           = data.aws_iam_policy_document.scheduler[0].json
  common_tags           = local.tags
}

resource "aws_scheduler_schedule" "this" {
  for_each = {
    for s in var.cron_schedules : "${s.name}-${var.db_identifier}" => s if local.scheduler_enabled
  }

  name                         = each.key
  description                  = each.value.description
  schedule_expression          = each.value.schedule_expression
  schedule_expression_timezone = var.scheduler_timezone

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:rds:${local.cron_actions[each.value.action]}"
    role_arn = module.eventbridge_scheduler_role[0].arn
    input    = jsonencode({ DbClusterIdentifier = module.aurora.cluster_id })
  }
}
