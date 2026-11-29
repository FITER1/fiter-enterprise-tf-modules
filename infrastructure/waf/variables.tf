variable "name" {
  description = "Name of the web ACL; also used for metric names and the log group suffix."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,80}$", var.name))
    error_message = "name must be 1-80 characters of letters, digits, hyphens or underscores."
  }
}

variable "description" {
  description = "Description of the web ACL."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}

variable "managed_rule_groups" {
  description = "AWS managed rule groups attached to the web ACL. override_action 'none' enforces the group's actions, 'count' only counts matches. excluded_rules are set to count (the AWS provider v6 replacement for excluded_rule); rule_action_overrides[].action is one of allow, block, count."
  type = list(object({
    name                  = string
    vendor_name           = optional(string, "AWS")
    priority              = number
    override_action       = optional(string, "none")
    excluded_rules        = optional(list(string), [])
    rule_action_overrides = optional(list(object({ name = string, action = string })), [])
  }))
  default = [
    { name = "AWSManagedRulesCommonRuleSet", priority = 10, excluded_rules = ["SizeRestrictions_BODY"] },
    { name = "AWSManagedRulesKnownBadInputsRuleSet", priority = 20 },
    { name = "AWSManagedRulesAmazonIpReputationList", priority = 30 },
  ]

  validation {
    condition     = length(distinct(var.managed_rule_groups[*].priority)) == length(var.managed_rule_groups)
    error_message = "managed_rule_groups priorities must be unique."
  }

  validation {
    condition     = length(distinct(var.managed_rule_groups[*].name)) == length(var.managed_rule_groups)
    error_message = "managed_rule_groups names must be unique."
  }

  validation {
    condition     = alltrue([for g in var.managed_rule_groups : contains(["none", "count"], g.override_action)])
    error_message = "override_action must be \"none\" or \"count\"."
  }

  validation {
    condition     = alltrue([for g in var.managed_rule_groups : alltrue([for o in g.rule_action_overrides : contains(["allow", "block", "count"], o.action)])])
    error_message = "rule_action_overrides[].action must be allow, block or count."
  }
}

variable "rate_limit" {
  description = "Requests per 5 minutes per IP before the rate rule triggers. null disables the rule."
  type        = number
  default     = null

  validation {
    condition     = var.rate_limit == null || (var.rate_limit >= 10 && var.rate_limit <= 2000000000)
    error_message = "rate_limit must be between 10 and 2000000000."
  }
}

variable "rate_limit_action" {
  description = "Action when the rate limit is exceeded: block or count."
  type        = string
  default     = "block"

  validation {
    condition     = contains(["block", "count"], var.rate_limit_action)
    error_message = "rate_limit_action must be \"block\" or \"count\"."
  }
}

variable "rate_limit_priority" {
  description = "Priority of the rate rule. null places it after the highest managed rule group priority."
  type        = number
  default     = null

  validation {
    condition     = var.rate_limit_priority == null || !contains(var.managed_rule_groups[*].priority, var.rate_limit_priority)
    error_message = "rate_limit_priority must not equal any managed_rule_groups priority."
  }
}

variable "enable_logging" {
  description = "Send web ACL logs to a CloudWatch log group named aws-waf-logs-<name>."
  type        = bool
  default     = false
}

variable "log_retention_in_days" {
  description = "Retention of the WAF log group when enable_logging is true."
  type        = number
  default     = 30
}
