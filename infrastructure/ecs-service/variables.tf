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
  description = "Listener rule priority. Must be above 50: fineract-ecs reserves 5, 15 and 50."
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

variable "tags" {
  description = "Tags applied to all resources."
  type        = map(string)
  default     = {}
}
