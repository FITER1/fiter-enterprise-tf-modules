/*
 * # WAF Module
 *
 * Regional WAFv2 web ACL with AWS managed rule groups, an optional rate-based rule and optional CloudWatch logging.
 *
*/

locals {
  rate_limit_priority = coalesce(var.rate_limit_priority, length(var.managed_rule_groups) == 0 ? 0 : max(var.managed_rule_groups[*].priority...) + 1)
  logging_enabled     = var.enable_logging ? 1 : 0

  rule_overrides = {
    for g in var.managed_rule_groups : g.name => concat(
      [for r in g.excluded_rules : { name = r, action = "count" }],
      g.rule_action_overrides,
    )
  }
}

resource "aws_wafv2_web_acl" "this" {
  name        = var.name
  description = var.description
  scope       = "REGIONAL"
  tags        = var.tags

  default_action {
    allow {}
  }

  dynamic "rule" {
    for_each = var.managed_rule_groups

    content {
      name     = rule.value.name
      priority = rule.value.priority

      override_action {
        dynamic "none" {
          for_each = rule.value.override_action == "none" ? [1] : []
          content {}
        }
        dynamic "count" {
          for_each = rule.value.override_action == "count" ? [1] : []
          content {}
        }
      }

      statement {
        managed_rule_group_statement {
          name        = rule.value.name
          vendor_name = rule.value.vendor_name

          dynamic "rule_action_override" {
            for_each = local.rule_overrides[rule.value.name]

            content {
              name = rule_action_override.value.name

              action_to_use {
                dynamic "allow" {
                  for_each = rule_action_override.value.action == "allow" ? [1] : []
                  content {}
                }
                dynamic "block" {
                  for_each = rule_action_override.value.action == "block" ? [1] : []
                  content {}
                }
                dynamic "count" {
                  for_each = rule_action_override.value.action == "count" ? [1] : []
                  content {}
                }
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${var.name}-${rule.value.name}"
        sampled_requests_enabled   = true
      }
    }
  }

  dynamic "rule" {
    for_each = var.rate_limit == null ? [] : [var.rate_limit]

    content {
      name     = "${var.name}-rate-limit"
      priority = local.rate_limit_priority

      action {
        dynamic "block" {
          for_each = var.rate_limit_action == "block" ? [1] : []
          content {}
        }
        dynamic "count" {
          for_each = var.rate_limit_action == "count" ? [1] : []
          content {}
        }
      }

      statement {
        rate_based_statement {
          limit              = rule.value
          aggregate_key_type = "IP"
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${var.name}-rate-limit"
        sampled_requests_enabled   = true
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = var.name
    sampled_requests_enabled   = true
  }
}

resource "aws_cloudwatch_log_group" "this" {
  count = local.logging_enabled

  name              = "aws-waf-logs-${var.name}"
  retention_in_days = var.log_retention_in_days
  tags              = var.tags
}

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  count = local.logging_enabled

  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [aws_cloudwatch_log_group.this[0].arn]
}
