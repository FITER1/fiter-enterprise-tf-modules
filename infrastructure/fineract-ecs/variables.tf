variable "name" {
  description = "Base name for all resources (max 50 characters)."
  type        = string
}

variable "alb_name" {
  description = "ALB name (max 32 characters). Defaults to `name`."
  type        = string
  default     = null

  validation {
    condition     = length(coalesce(var.alb_name, var.name)) <= 32
    error_message = "The effective ALB name (alb_name, or name when unset) must be at most 32 characters; set alb_name to a shorter value."
  }
}

variable "aws_region" {
  description = "AWS region for CloudWatch log configuration."
  type        = string
}

variable "tags" {
  description = "Additional tags applied to all resources."
  type        = map(string)
  default     = {}
}

variable "vpc_id" {
  description = "VPC ID where resources are created."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for the ALB."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for ECS tasks."
  type        = list(string)
}

variable "ecs_cluster_arn" {
  description = "ECS cluster ARN for services."
  type        = string
}

variable "enable_https" {
  description = "Serve HTTPS on 443 with HTTP 80 redirecting to it. Requires acm_certificate_arn. When false, allow_insecure_http must be true. Explicit so the listener layout is known at plan even when the certificate is created in the same apply."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition     = !var.enable_https || (var.acm_certificate_arn != null && var.acm_certificate_arn != "")
    error_message = "enable_https = true requires a non-empty acm_certificate_arn."
  }

  validation {
    condition     = var.enable_https || var.allow_insecure_http
    error_message = "Set enable_https = true (with acm_certificate_arn) to serve HTTPS, or set allow_insecure_http = true (development only) to serve plain HTTP."
  }

  validation {
    condition     = var.enable_https || var.acm_certificate_arn == null || var.acm_certificate_arn == ""
    error_message = "acm_certificate_arn is set but enable_https = false; set enable_https = true to use it."
  }
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for the HTTPS listener; used only when enable_https is true. May be unknown at plan time."
  type        = string
  default     = ""
}

variable "allow_insecure_http" {
  description = "Allow serving plain HTTP on port 80 when enable_https is false. Development only; production must set enable_https."
  type        = bool
  default     = false
}

variable "alb_internal" {
  description = "Whether the ALB is internal."
  type        = bool
  default     = false
}

variable "alb_deletion_protection" {
  description = "Enable deletion protection on the ALB."
  type        = bool
  default     = true
}

variable "alb_ssl_policy" {
  description = "SSL policy for the HTTPS listener; only used when enable_https is true."
  type        = string
  default     = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  nullable    = false

  validation {
    condition     = length(trimspace(var.alb_ssl_policy)) > 0
    error_message = "alb_ssl_policy must be a non-empty SSL policy name."
  }
}

variable "alb_access_logs_bucket" {
  description = "S3 bucket name for ALB access logs. When null, access logs are disabled. The bucket policy must allow the regional ELB log delivery principal, and the bucket must use SSE-S3 (not KMS) encryption."
  type        = string
  default     = null

  validation {
    condition     = var.alb_access_logs_bucket == null || try(length(trimspace(var.alb_access_logs_bucket)) > 0, false)
    error_message = "alb_access_logs_bucket must be null or a non-empty bucket name."
  }
}

variable "alb_access_logs_prefix" {
  description = "Optional S3 key prefix for ALB access logs; only used when alb_access_logs_bucket is set."
  type        = string
  default     = null
}

variable "associate_waf" {
  description = "Associate waf_web_acl_arn with the ALB. Set to true to use waf_web_acl_arn; this must be known at plan time, unlike waf_web_acl_arn."
  type        = bool
  default     = false
  nullable    = false
}

variable "waf_web_acl_arn" {
  description = "WAFv2 web ACL ARN to associate with the ALB when associate_waf is true; must be null otherwise."
  type        = string
  default     = null

  validation {
    condition     = var.associate_waf ? try(length(trimspace(var.waf_web_acl_arn)) > 0, false) : var.waf_web_acl_arn == null
    error_message = "waf_web_acl_arn must be a non-empty ARN when associate_waf is true and null when it is false."
  }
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
  description = "5xx responses per 60-second period above which each 5xx alarm fires; applied separately to the ELB-generated and the target 5xx alarms, not summed."
  type        = number
  default     = 10
  nullable    = false

  validation {
    condition     = var.alarm_alb_5xx_threshold >= 0
    error_message = "alarm_alb_5xx_threshold must be >= 0."
  }
}

variable "alarm_cpu_threshold" {
  description = "Average service CPU utilization percentage that triggers the CPU alarms."
  type        = number
  default     = 80
  nullable    = false

  validation {
    condition     = var.alarm_cpu_threshold >= 0 && var.alarm_cpu_threshold <= 100
    error_message = "alarm_cpu_threshold must be between 0 and 100."
  }
}

variable "alarm_memory_threshold" {
  description = "Average service memory utilization percentage that triggers the memory alarms."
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
  description = "Number of 60-second periods, out of alarm_evaluation_periods, that must breach for the 5xx alarms to fire (M of N). Capped at alarm_evaluation_periods."
  type        = number
  default     = 3
  nullable    = false

  validation {
    condition     = var.alarm_5xx_datapoints_to_alarm >= 1 && floor(var.alarm_5xx_datapoints_to_alarm) == var.alarm_5xx_datapoints_to_alarm
    error_message = "alarm_5xx_datapoints_to_alarm must be an integer of at least 1."
  }
}

variable "container_port" {
  description = "Container port exposed by the Fineract image."
  type        = number
  default     = 8080
}

variable "assign_public_ip" {
  description = "Assign a public IP to tasks. Should remain false for private subnets."
  type        = bool
  default     = false
}

variable "enable_execute_command" {
  description = "Enable ECS exec for services."
  type        = bool
  default     = false
}

variable "log_retention_in_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 90

  validation {
    condition     = contains([0, 1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_in_days)
    error_message = "log_retention_in_days must be a value CloudWatch Logs accepts (0 for never expire)."
  }
}

variable "log_kms_key_arn" {
  description = "Optional KMS key ARN used to encrypt the CloudWatch log group. The key policy must allow the logs service."
  type        = string
  default     = null

  validation {
    condition     = var.log_kms_key_arn == null || try(length(trimspace(var.log_kms_key_arn)) > 0, false)
    error_message = "log_kms_key_arn must be null or a non-empty ARN."
  }
}

variable "create_task_role" {
  description = "Create a task role per service. Set to false to use task_role_arn instead; this must be known at plan time, unlike task_role_arn."
  type        = bool
  default     = true
  nullable    = false
}

variable "task_role_arn" {
  description = "IAM role ARN used as the task role by the services and the migration task when create_task_role is false; must be empty otherwise. When create_task_role is true each service gets a module-created task role and the migration task has none."
  type        = string
  default     = ""
  nullable    = false

  validation {
    condition     = var.create_task_role ? var.task_role_arn == "" : length(trimspace(var.task_role_arn)) > 0
    error_message = "task_role_arn must be set when create_task_role is false and empty when it is true."
  }
}

variable "task_execution_role_policy_arns" {
  description = "Additional managed policy ARNs to attach to the ECS task execution role. The caller must grant this role secretsmanager:GetSecretValue on the ARNs in var.secrets (and kms:Decrypt for customer-managed KMS keys); the module does not."
  type        = map(string)
  default     = {}
}

variable "image" {
  description = "Container image URI for Fineract."
  type        = string
}

variable "database_host" {
  description = "Database hostname."
  type        = string

  validation {
    condition     = length(trimspace(var.database_host)) > 0
    error_message = "database_host must be a non-empty hostname."
  }
}

variable "database_engine" {
  description = "Database engine: mysql, postgresql or mariadb."
  type        = string

  validation {
    condition     = contains(["mysql", "postgresql", "mariadb"], var.database_engine)
    error_message = "database_engine must be mysql, postgresql or mariadb."
  }
}

variable "database_port" {
  description = "Database port."
  type        = number
}

variable "container_healthcheck_command" {
  description = "Override for the ECS container health check command. When null, busybox wget is run against container_port and healthcheck_path (app_metrics_healthcheck_path when enable_app_metrics is true); set this for images without busybox/wget."
  type        = list(string)
  default     = null

  validation {
    condition     = var.container_healthcheck_command == null || try(length(var.container_healthcheck_command) > 0, false)
    error_message = "container_healthcheck_command must be null or a non-empty list."
  }
}

variable "healthcheck_path" {
  description = "HTTP path used by the ALB target group health checks and the default container health check; with enable_app_metrics, app_metrics_healthcheck_path is used instead. Must start with / and contain no single quote."
  type        = string

  validation {
    condition     = startswith(var.healthcheck_path, "/") && !strcontains(var.healthcheck_path, "'")
    error_message = "healthcheck_path must start with / and must not contain a single quote."
  }
}

variable "env" {
  description = "Environment variables applied to every Fineract service and the migration task."
  type        = map(any)
}

variable "instances" {
  description = "Per-instance settings (reader, writer, batchworker, batchmanager, migration): enablement, replicas, CPU/memory, autoscaling and extra env."
  type = object({
    reader = object({
      enabled                           = bool
      replicas                          = number
      memory                            = optional(number, 4096)
      cpu                               = optional(number, 2048)
      autoscaling_enabled               = bool
      minReplicas                       = number
      maxReplicas                       = number
      targetCPUUtilizationPercentage    = number
      targetMemoryUtilizationPercentage = number
      env                               = map(any)
    })
    writer = object({
      enabled                           = bool
      replicas                          = number
      memory                            = optional(number, 4096)
      cpu                               = number
      autoscaling_enabled               = bool
      minReplicas                       = number
      maxReplicas                       = number
      targetCPUUtilizationPercentage    = number
      targetMemoryUtilizationPercentage = number
      env                               = map(any)
    })
    batchworker = object({
      enabled                           = bool
      replicas                          = number
      memory                            = optional(number, 2048)
      cpu                               = number
      autoscaling_enabled               = bool
      minReplicas                       = number
      maxReplicas                       = number
      targetCPUUtilizationPercentage    = number
      targetMemoryUtilizationPercentage = number
      env                               = map(any)
    })
    batchmanager = object({
      enabled                           = bool
      replicas                          = number
      memory                            = optional(number, 4096)
      cpu                               = number
      autoscaling_enabled               = bool
      minReplicas                       = number
      maxReplicas                       = number
      targetCPUUtilizationPercentage    = number
      targetMemoryUtilizationPercentage = number
      env                               = map(any)
    })
    migration = object({
      enabled = bool
      memory  = optional(number, 2048)
      cpu     = number
      env     = map(any)
    })
  })

  validation {
    condition = alltrue([
      for name, i in var.instances :
      i.cpu == null ? (name != "writer" && !i.enabled) : contains([256, 512, 1024, 2048, 4096, 8192, 16384], i.cpu)
    ])
    error_message = "Each instance cpu must be a Fargate size: 256, 512, 1024, 2048, 4096, 8192 or 16384. cpu may be null only on a disabled instance (never the writer)."
  }

  validation {
    condition = !(
      !var.instances.reader.enabled && !var.instances.batchmanager.enabled && !var.instances.batchworker.enabled &&
      (var.instances.writer.replicas > 1 || var.instances.writer.autoscaling_enabled)
    )
    error_message = "Enable batchworker (and optionally batchmanager) to scale the writer: with reader, batchmanager and batchworker all disabled the writer runs scheduled jobs itself, so writer replicas > 1 or writer autoscaling would run the scheduler on every replica."
  }

  validation {
    condition     = !(var.instances.reader.enabled && !var.instances.batchmanager.enabled && !var.instances.batchworker.enabled)
    error_message = "instances.reader is enabled while batchmanager and batchworker are both disabled; scheduler and COB jobs would never run. Enable batchworker (or batchmanager and batchworker), or disable reader."
  }

  validation {
    condition     = !(var.instances.batchmanager.enabled && !var.instances.batchworker.enabled)
    error_message = "instances.batchmanager is enabled while batchworker is disabled; the manager only dispatches partitions, so scheduler and COB jobs would never run. Enable batchworker or disable batchmanager."
  }
}

variable "secrets" {
  description = "Secrets Manager secrets injected as container secrets, keyed by environment variable name. arn is the full secret ARN (including the random suffix); key selects a JSON key within the secret (null injects the whole secret string). Rendered as <arn>:<key>:: . The caller must grant the task execution role secretsmanager:GetSecretValue on these ARNs (and kms:Decrypt for customer-managed KMS keys), e.g. via task_execution_role_policy_arns; the module does not."
  default     = {}
  type = map(object({
    arn = string
    key = optional(string)
  }))

  validation {
    condition     = alltrue([for s in values(var.secrets) : can(regex("^arn:aws[a-z-]*:secretsmanager:", s.arn))])
    error_message = "Each secrets entry must have a full Secrets Manager secret ARN including the 6-character suffix."
  }

  validation {
    condition     = alltrue([for s in values(var.secrets) : s.key == null || try(length(trimspace(s.key)) > 0, false)])
    error_message = "secrets key must be null or a non-empty JSON key."
  }

  validation {
    condition     = alltrue([for s in values(var.secrets) : s.key == null || try(!strcontains(s.key, ":"), true)])
    error_message = "secrets key must not contain ':'."
  }
}

variable "fineract_tenant_db" {
  description = "Name of the Fineract tenant store database."
  type        = string
}

variable "fineract_default_tenant" {
  description = "Identifier of the default Fineract tenant."
  type        = string
}

variable "fineract_default_tenant_db" {
  description = "Name of the default Fineract tenant database (FINERACT_DEFAULT_TENANTDB_NAME); separate from the tenant store fineract_tenant_db."
  type        = string
  default     = "fineract_default"
  nullable    = false

  validation {
    condition     = length(trimspace(var.fineract_default_tenant_db)) > 0
    error_message = "fineract_default_tenant_db must be a non-empty database name."
  }
}

variable "enable_admin_password_rotation" {
  description = "Run the non-essential admin password sidecar on the writer task. Must be a plan-time known value (it drives resource counts, so it cannot depend on a secret created in the same apply) and requires admin_password_secret_arn, which may itself be unknown until apply."
  type        = bool
  default     = false
  nullable    = false
}

variable "admin_password_secret_arn" {
  description = "Secrets Manager secret ARN (plain string) holding the desired password for the Fineract `mifos` admin user. Required when enable_admin_password_rotation is true; the sidecar on the writer task sets that password via the Fineract API (new value, then the default `password`, then admin_password_previous_secret_arn). Ignored when the flag is false. The value must satisfy Fineract's password policy. The module grants the task execution role secretsmanager:GetSecretValue on it (add kms:Decrypt through task_execution_role_policy_arns for a customer-managed key)."
  type        = string
  default     = null

  validation {
    condition     = var.admin_password_secret_arn == null || can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:.+-[A-Za-z0-9]{6}$", var.admin_password_secret_arn))
    error_message = "admin_password_secret_arn must be null or a full Secrets Manager secret ARN including the 6-character suffix."
  }
}

variable "enable_admin_password_previous" {
  description = "Inject admin_password_previous_secret_arn into the sidecar as PREVIOUS_PASSWORD. Must be plan-time known; requires enable_admin_password_rotation."
  type        = bool
  default     = false
  nullable    = false
}

variable "admin_password_previous_secret_arn" {
  description = "Optional Secrets Manager secret ARN (plain string) holding the previous `mifos` password, tried after the default when the current password does not log in. Must exist with a value; it is injected through the task definition, so a missing secret or version fails the writer task launch. Ignored unless enable_admin_password_rotation is true."
  type        = string
  default     = null

  validation {
    condition     = var.admin_password_previous_secret_arn == null || can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:.+-[A-Za-z0-9]{6}$", var.admin_password_previous_secret_arn))
    error_message = "admin_password_previous_secret_arn must be null or a full Secrets Manager secret ARN including the 6-character suffix."
  }
}

variable "admin_password_sidecar_image" {
  description = "Image for the admin password sidecar; needs a POSIX shell, curl and jq."
  type        = string
  default     = "badouralix/curl-jq:alpine@sha256:d51127c25948d1e3008903970d7aab91444c930f831ada62896415c3ba4f25dd"
  nullable    = false
}

variable "enable_app_metrics" {
  description = "Run an ADOT collector sidecar in each long-running service that scrapes the Fineract Prometheus actuator on localhost and writes allowlisted metrics as EMF events to the module log group /ecs/<name>/metrics, and move the actuator to a task-local management port with a health additional path (healthcheck paths switch to app_metrics_healthcheck_path). The caller must expose the prometheus endpoint (FINERACT_MANAGEMENT_ENDPOINT_WEB_EXPOSURE_INCLUDE)."
  type        = bool
  default     = false
  nullable    = false
}

variable "app_metrics_namespace" {
  description = "CloudWatch namespace for the app metrics. Null uses Fineract/<name>."
  type        = string
  default     = null
}

variable "app_metrics_collector_image" {
  description = "ADOT collector image for the app-metrics sidecar (needs the prometheus receiver and awsemf exporter)."
  type        = string
  default     = "public.ecr.aws/aws-observability/aws-otel-collector:v0.52.0"
  nullable    = false
}

variable "app_metrics_management_port" {
  description = "Task-local Spring management port serving the actuator when enable_app_metrics is true (MANAGEMENT_SERVER_PORT). Not published through port mappings, target groups or security groups."
  type        = number
  default     = 8081
  nullable    = false

  validation {
    condition     = var.app_metrics_management_port >= 1 && var.app_metrics_management_port <= 65535 && floor(var.app_metrics_management_port) == var.app_metrics_management_port && var.app_metrics_management_port != var.container_port
    error_message = "app_metrics_management_port must be an integer port between 1 and 65535 that differs from container_port."
  }
}

variable "app_metrics_healthcheck_path" {
  description = "Health path served on container_port by the additional-path health group (server:/healthz under the Fineract context path) when enable_app_metrics is true; change only if the image context path is not /fineract-provider; replaces healthcheck_path for the ALB target groups, the default container health check and the admin-password sidecar. Must start with / and contain no single quote."
  type        = string
  default     = "/fineract-provider/healthz"
  nullable    = false

  validation {
    condition     = startswith(var.app_metrics_healthcheck_path, "/") && !strcontains(var.app_metrics_healthcheck_path, "'")
    error_message = "app_metrics_healthcheck_path must start with / and must not contain a single quote."
  }
}

variable "health_check_grace_period_seconds" {
  description = "Seconds ECS ignores load balancer health checks after a task starts; Fineract boot takes about 4-5 minutes."
  type        = number
  default     = 600
  nullable    = false

  validation {
    condition     = var.health_check_grace_period_seconds >= 0 && var.health_check_grace_period_seconds <= 2147483647
    error_message = "health_check_grace_period_seconds must be between 0 and 2147483647."
  }
}
