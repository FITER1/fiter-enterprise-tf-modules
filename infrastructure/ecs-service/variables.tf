variable "name" {
  description = "Service name. Used verbatim for the service, task role, task execution role, task security group and log group (no name_prefix)."
  type        = string
}

variable "cluster_arn" {
  description = "ARN of the ECS cluster to run the service on."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the target group and task security group."
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for the Fargate tasks."
  type        = list(string)
}

variable "assign_public_ip" {
  description = "Assign a public IP to the tasks."
  type        = bool
  default     = false
}

variable "alb_listener_arn" {
  description = "ARN of the existing ALB listener the listener rule attaches to."
  type        = string
}

variable "alb_security_group_id" {
  description = "Security group ID of the ALB; the only source allowed to reach the tasks on container_port."
  type        = string
}

variable "image" {
  description = "Container image."
  type        = string
}

variable "container_port" {
  description = "Container port exposed to the ALB."
  type        = number
}

variable "path_patterns" {
  description = "Path patterns the listener rule matches."
  type        = list(string)

  validation {
    condition     = length(var.path_patterns) > 0
    error_message = "path_patterns must not be empty."
  }
}

variable "host_headers" {
  description = "Optional host headers the listener rule also requires."
  type        = list(string)
  default     = []
}

variable "listener_rule_priority" {
  description = "Listener rule priority. Must be above 50: fineract-ecs reserves 1, 5, 15 and 50."
  type        = number

  validation {
    condition     = var.listener_rule_priority > 50 && var.listener_rule_priority <= 50000
    error_message = "listener_rule_priority must be between 51 and 50000 (fineract-ecs reserves 5, 15 and 50)."
  }
}

variable "autoscaling_min_capacity" {
  description = "Minimum task count. Also the initial desired count; the service ignores desired_count changes after create (upstream), so Application Auto Scaling owns the count within min and max."
  type        = number
  default     = 1

  validation {
    condition     = var.autoscaling_min_capacity >= 1
    error_message = "autoscaling_min_capacity must be at least 1."
  }
}

variable "autoscaling_max_capacity" {
  description = "Maximum task count. Set equal to autoscaling_min_capacity for a fixed count (CPU/memory target tracking stays enabled but cannot move it)."
  type        = number
  default     = 1

  validation {
    condition     = var.autoscaling_max_capacity >= var.autoscaling_min_capacity
    error_message = "autoscaling_max_capacity must be greater than or equal to autoscaling_min_capacity."
  }
}

variable "cpu" {
  description = "Task CPU units."
  type        = number
  default     = 256
}

variable "memory" {
  description = "Task memory in MiB."
  type        = number
  default     = 512
}

variable "environment" {
  description = "Container environment variables."
  type        = map(string)
  default     = {}
}

variable "secrets" {
  description = "Secrets Manager secrets injected as container secrets, keyed by environment variable name. arn is the full secret ARN (including the random suffix); key selects a JSON key within the secret (null injects the whole secret string). The task execution role is granted secretsmanager:GetSecretValue on these ARNs; kms:Decrypt for customer-managed keys is the caller's."
  type = map(object({
    arn = string
    key = optional(string)
  }))
  default = {}

  validation {
    condition     = alltrue([for s in values(var.secrets) : can(regex("^arn:aws[a-z-]*:secretsmanager:", s.arn))])
    error_message = "Each secrets entry must have a full Secrets Manager secret ARN (arn:aws:secretsmanager:...)."
  }
}

variable "health_check_path" {
  description = "Target group health check path."
  type        = string
  default     = "/"
}

variable "aws_region" {
  description = "AWS region for the awslogs driver."
  type        = string
}

variable "log_retention_in_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 30
}

variable "alarm_actions" {
  description = "ARNs notified (for example SNS topics) when a CloudWatch alarm fires. When empty, no alarms are created."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.alarm_actions : length(trimspace(arn)) > 0])
    error_message = "alarm_actions must not contain empty strings."
  }
}

variable "alarm_alb_5xx_threshold" {
  description = "Target 5xx responses per 60-second period above which the target 5xx alarm fires."
  type        = number
  default     = 10
  nullable    = false

  validation {
    condition     = var.alarm_alb_5xx_threshold >= 0
    error_message = "alarm_alb_5xx_threshold must be >= 0."
  }
}

variable "alarm_cpu_threshold" {
  description = "Average service CPU utilization percentage that triggers the CPU alarm."
  type        = number
  default     = 80
  nullable    = false

  validation {
    condition     = var.alarm_cpu_threshold >= 0 && var.alarm_cpu_threshold <= 100
    error_message = "alarm_cpu_threshold must be between 0 and 100."
  }
}

variable "alarm_memory_threshold" {
  description = "Average service memory utilization percentage that triggers the memory alarm."
  type        = number
  default     = 80
  nullable    = false

  validation {
    condition     = var.alarm_memory_threshold >= 0 && var.alarm_memory_threshold <= 100
    error_message = "alarm_memory_threshold must be between 0 and 100."
  }
}

variable "alarm_evaluation_periods" {
  description = "Number of 60-second periods evaluated for each alarm."
  type        = number
  default     = 5
  nullable    = false

  validation {
    condition     = var.alarm_evaluation_periods >= 1 && floor(var.alarm_evaluation_periods) == var.alarm_evaluation_periods && var.alarm_evaluation_periods <= 1440
    error_message = "alarm_evaluation_periods must be an integer between 1 and 1440."
  }
}

variable "alarm_5xx_datapoints_to_alarm" {
  description = "Number of 60-second periods, out of alarm_evaluation_periods, that must breach for the target 5xx alarm to fire (M of N). Capped at alarm_evaluation_periods."
  type        = number
  default     = 3
  nullable    = false

  validation {
    condition     = var.alarm_5xx_datapoints_to_alarm >= 1 && floor(var.alarm_5xx_datapoints_to_alarm) == var.alarm_5xx_datapoints_to_alarm
    error_message = "alarm_5xx_datapoints_to_alarm must be an integer of at least 1."
  }
}

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}
