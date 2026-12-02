variable "create" {
  description = "Whether to create any resources."
  type        = bool
  default     = true
}

variable "name" {
  description = "Name of the organization budget. Also the prefix for per-account budgets, the anomaly monitor and anomaly subscriptions."
  type        = string
  default     = "organization-monthly"
}

variable "limit_amount" {
  description = "Monthly cost limit of the organization budget, in `limit_unit`. Required; size it for your environment."
  type        = number

  validation {
    condition     = var.limit_amount != null && try(var.limit_amount > 0, false)
    error_message = "limit_amount must be set to a value greater than 0."
  }
}

variable "limit_unit" {
  description = "Currency unit of every budget limit."
  type        = string
  default     = "USD"
}

variable "notifications" {
  description = "Notifications applied to every budget. Each is sent to `subscriber_emails` and `sns_topic_arn`."
  type = list(object({
    threshold           = number
    threshold_type      = string
    notification_type   = string
    comparison_operator = optional(string, "GREATER_THAN")
  }))
  default = [
    { threshold = 80, threshold_type = "PERCENTAGE", notification_type = "ACTUAL" },
    { threshold = 100, threshold_type = "PERCENTAGE", notification_type = "FORECASTED" },
  ]

  validation {
    condition     = alltrue([for n in var.notifications : contains(["PERCENTAGE", "ABSOLUTE_VALUE"], n.threshold_type)])
    error_message = "threshold_type must be PERCENTAGE or ABSOLUTE_VALUE."
  }

  validation {
    condition     = alltrue([for n in var.notifications : contains(["ACTUAL", "FORECASTED"], n.notification_type)])
    error_message = "notification_type must be ACTUAL or FORECASTED."
  }

  validation {
    condition     = alltrue([for n in var.notifications : contains(["GREATER_THAN", "LESS_THAN", "EQUAL_TO"], n.comparison_operator)])
    error_message = "comparison_operator must be GREATER_THAN, LESS_THAN or EQUAL_TO."
  }
}

variable "subscriber_emails" {
  description = "Email addresses that receive budget notifications and daily anomaly summaries."
  type        = list(string)
  default     = []

  validation {
    condition     = length(var.notifications) == 0 || length(var.subscriber_emails) > 0 || var.sns_topic_arn != null
    error_message = "At least one subscriber (subscriber_emails or sns_topic_arn) is required when notifications is non-empty."
  }
}

variable "sns_topic_arn" {
  description = "Existing SNS topic that also receives budget notifications and immediate anomaly alerts. The module does not create a topic."
  type        = string
  default     = null
}

variable "account_budgets" {
  description = "Per-account monthly budgets keyed by a short name. Each is filtered by LinkedAccount and uses the shared notifications. `name` defaults to `<name>-<key>`."
  type = map(object({
    account_id   = string
    limit_amount = number
    name         = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for v in values(var.account_budgets) : v.limit_amount > 0])
    error_message = "Every account budget limit_amount must be greater than 0."
  }

  validation {
    condition     = alltrue([for v in values(var.account_budgets) : can(regex("^[0-9]{12}$", v.account_id))])
    error_message = "Every account budget account_id must be a 12-digit AWS account ID."
  }

  validation {
    condition     = !contains(keys(var.account_budgets), "organization")
    error_message = "account_budgets must not use the key `organization`; it is reserved for the organization budget."
  }
}

variable "anomaly_detection_enabled" {
  description = "Whether to create the SERVICE anomaly monitor (unless `anomaly_monitor_arn` is set) and its subscriptions. Requires at least one subscriber."
  type        = bool
  default     = true

  validation {
    condition     = !var.anomaly_detection_enabled || length(var.subscriber_emails) > 0 || var.sns_topic_arn != null
    error_message = "anomaly_detection_enabled requires at least one subscriber (subscriber_emails or sns_topic_arn)."
  }
}

variable "anomaly_monitor_arn" {
  description = "ARN of an existing AWS-services anomaly monitor (for example `Default-Services-Monitor`) to reuse. When null the module creates one; AWS allows only one per account."
  type        = string
  default     = null

  validation {
    condition     = var.anomaly_monitor_arn == null || can(regex("^arn:aws[a-z-]*:ce::[0-9]{12}:anomalymonitor/.+$", var.anomaly_monitor_arn))
    error_message = "anomaly_monitor_arn must be a Cost Explorer anomaly monitor ARN (arn:aws:ce::<account-id>:anomalymonitor/<id>)."
  }
}

variable "anomaly_threshold_usd" {
  description = "Absolute total anomaly impact in USD at or above which an alert is sent. Required when anomaly_detection_enabled is true."
  type        = number
  default     = null

  validation {
    condition     = !var.anomaly_detection_enabled || (var.anomaly_threshold_usd != null && try(var.anomaly_threshold_usd > 0, false))
    error_message = "anomaly_threshold_usd must be set to a value greater than 0 when anomaly_detection_enabled is true."
  }
}

variable "tags" {
  description = "Tags applied to all taggable resources."
  type        = map(string)
  default     = {}
}
