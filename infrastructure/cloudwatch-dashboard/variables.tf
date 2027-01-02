variable "name" {
  description = "Dashboard name."
  type        = string
}

variable "aws_region" {
  description = "AWS region the widgets query."
  type        = string
}

variable "alb_arn_suffix" {
  description = "ARN suffix of the Application Load Balancer (app/NAME/ID), for example the alb_arn_suffix output of fineract-ecs."
  type        = string
}

variable "cluster_name" {
  description = "ECS cluster name."
  type        = string
}

variable "db_cluster_identifier" {
  description = "Aurora DB cluster identifier (DBClusterIdentifier dimension)."
  type        = string
}

variable "services" {
  description = "Fineract services keyed by label (for example reader, writer). service_name is the ECS service name; target_group_arn_suffix (optional, from the service_target_group_arn_suffixes output of fineract-ecs) adds the healthy and unhealthy hosts widget; null omits it."
  type = map(object({
    service_name            = string
    target_group_arn_suffix = optional(string)
  }))
}

variable "webapp" {
  description = "Webapp service. When set, a webapp row is added; null omits it. target_group_arn_suffix is optional as for services."
  type = object({
    service_name            = string
    target_group_arn_suffix = optional(string)
  })
  default = null
}

variable "app_metrics_namespace" {
  description = "CloudWatch namespace of the fineract-ecs app metrics (Fineract/<name> by default). When set, a JVM and Hikari row is added; null omits it."
  type        = string
  default     = null
}

variable "alarm_arns" {
  description = "Alarm ARNs shown in the alarm status row. An empty list renders a text placeholder."
  type        = list(string)
  default     = []
}
