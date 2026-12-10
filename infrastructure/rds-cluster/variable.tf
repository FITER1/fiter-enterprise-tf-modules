variable "db_identifier" {
  type        = string
  description = "Name of Database Identifier"
  validation {
    condition     = can(regex("^[0-9A-Za-z-]+$", var.db_identifier))
    error_message = "Only alphanumeric characters and - are allowed"
  }
}

variable "engine" {
  type        = string
  description = "The database engine to use: aurora-postgresql or aurora-mysql"
  default     = "aurora-postgresql"
  validation {
    condition     = contains(["aurora-postgresql", "aurora-mysql"], var.engine)
    error_message = "engine must be aurora-postgresql or aurora-mysql"
  }
}

variable "engine_version" {
  type        = string
  description = "Engine version. Null = engine default (aurora-postgresql 16.13, aurora-mysql 8.4.mysql_aurora.8.4.12)"
  default     = null
}

variable "allow_major_version_upgrade" {
  type        = bool
  description = "Allow major engine version upgrades"
  default     = false
}

variable "rds_family" {
  type        = string
  description = "Cluster parameter group family. Null = engine default (aurora-postgresql16, aurora-mysql8.4)"
  default     = null
}

variable "cluster_parameters" {
  type = list(object({
    name         = string
    value        = string
    apply_method = optional(string, "immediate")
  }))
  description = "Extra cluster parameter group parameters"
  default     = []
}

variable "username" {
  type        = string
  description = "Username for the root account of db. Null = engine default (postgres, admin)"
  default     = null
}

variable "initial_db_name" {
  type        = string
  description = "Name of the db created initially"
  default     = null
}

variable "manage_master_user_password" {
  type        = bool
  description = "Let RDS manage the master user password in Secrets Manager"
  default     = true
}

variable "port" {
  type        = number
  description = "Port for the database. Null = engine default (5432, 3306)"
  default     = null
}

variable "instance_class" {
  type        = string
  description = "Instance class of the writer instance eg. db.t4g.medium"
}

variable "reader_enabled" {
  type        = bool
  description = "Create a reader instance (key `reader`, promotion tier 1)"
  default     = false
}

variable "reader_instance_class" {
  type        = string
  description = "Instance class of the reader. Defaults to `instance_class`"
  default     = null
}

variable "backtrack_window" {
  type        = number
  description = "Backtrack window in seconds (0-259200). aurora-mysql only; creation/restore only, cannot be enabled on an existing cluster. Null or 0 disables"
  default     = null

  validation {
    condition     = var.backtrack_window == null || var.backtrack_window == 0 || var.engine == "aurora-mysql"
    error_message = "backtrack_window is only supported with engine aurora-mysql"
  }
}

variable "storage_type" {
  type        = string
  description = "Cluster storage type. \"\" or \"aurora\" = Aurora Standard, \"aurora-iopt1\" = I/O-Optimized"
  default     = ""
}

variable "encrypt_db_storage" {
  type        = bool
  description = "Enable Storage Encryption"
  default     = true
}

variable "kms_key_id" {
  type        = string
  description = "KMS key ARN for storage encryption. Defaults to the aws/rds key"
  default     = null
}

variable "ca_cert_identifier" {
  type        = string
  default     = "rds-ca-rsa2048-g1"
  description = "CA certificate identifier, applied per instance (cluster-level is Multi-AZ DB cluster only)"
}

variable "vpc_id" {
  type        = string
  description = "Vpc to deploy the Cluster"
}

variable "subnets" {
  type        = list(string)
  description = "List of subnets to use for the DB subnet group"
}

variable "disable_rds_public_access" {
  type        = bool
  description = "Turn Off Public RDS Access"
  default     = false
}

variable "allowed_security_group_ids" {
  type        = list(string)
  description = "Security group IDs allowed to connect on the cluster port. Order-sensitive: append new IDs"
  default     = []

  validation {
    condition     = alltrue([for id in var.allowed_security_group_ids : can(regex("^sg-[0-9a-f]+$", id))])
    error_message = "Each allowed_security_group_ids entry must be a security group ID (sg-xxxxxxxx)."
  }
}

variable "allowed_cidr_blocks" {
  type        = list(string)
  description = "IPv4 CIDRs allowed to connect on the cluster port (e.g. the VPC CIDR). Order-sensitive: append new CIDRs"
  default     = []
}

variable "allow_self_ingress" {
  type        = bool
  description = "Allow the cluster security group to reach itself on the cluster port"
  default     = false
}

variable "security_group_name" {
  type        = string
  description = "Override the security group name. Defaults to `<db_identifier>-rds-sg`"
  default     = null
}

variable "backup_retention_period" {
  type        = number
  default     = 15
  description = "Number of Days to store Automated backup"
}

variable "backup_window" {
  type        = string
  description = "Daily time range for automated backups"
  default     = "03:00-06:00"
}

variable "maintenance_window" {
  type        = string
  description = "Weekly time range for maintenance"
  default     = "Mon:00:00-Mon:03:00"
}

variable "rds_db_delete_protection" {
  type        = bool
  description = "Whether the cluster should have delete protection enabled"
  default     = true
}

variable "skip_final_snapshot" {
  type        = bool
  description = "Skip the final DB snapshot on destroy"
  default     = true
}

variable "final_snapshot_identifier_prefix" {
  type        = string
  description = "Final snapshot identifier is `<prefix>-<db_identifier>-<random hex>` when skip_final_snapshot is false"
  default     = "final"
}

variable "apply_immediately" {
  type        = bool
  description = "Apply modifications immediately instead of in the next maintenance window"
  default     = false
}

variable "enabled_cloudwatch_logs_exports" {
  type        = list(string)
  description = "Log types exported to CloudWatch. Null = engine default (postgresql; audit, error, general, slowquery)"
  default     = null
}

variable "performance_insights_enabled" {
  type        = bool
  description = "Enable Performance Insights"
  default     = false
}

variable "performance_insights_retention_period" {
  type        = number
  description = "Performance Insights retention days (used when enabled)"
  default     = 7
}

variable "monitoring_interval" {
  type        = number
  description = "Enhanced Monitoring interval in seconds (0 disables)"
  default     = 0
}

variable "create_monitoring_role" {
  type        = bool
  description = "Create the enhanced monitoring IAM role (only when monitoring_interval > 0)"
  default     = false
}

variable "performance_insights_kms_key_id" {
  type        = string
  description = "KMS key ARN for Performance Insights. Defaults to the aws/rds key"
  default     = null
}

variable "database_insights_mode" {
  type        = string
  description = "Database Insights mode: standard or advanced. null = standard. advanced forces cluster and instance Performance Insights on with 465-day retention"
  default     = null

  validation {
    condition     = var.database_insights_mode == null || contains(["standard", "advanced"], coalesce(var.database_insights_mode, "standard"))
    error_message = "database_insights_mode must be null, standard or advanced"
  }
}

variable "snapshot_identifier" {
  type        = string
  description = "Cluster snapshot to restore from. Master username and DB name come from the snapshot (username/initial_db_name are not sent on restore); engine_version must be >= the snapshot's. Changes after creation are ignored"
  default     = null
}

variable "restore_to_point_in_time" {
  type = object({
    restore_to_time            = optional(string)
    restore_type               = optional(string)
    source_cluster_identifier  = optional(string)
    source_cluster_resource_id = optional(string)
    use_latest_restorable_time = optional(bool)
  })
  description = "Clone or point-in-time restore of an existing Aurora cluster"
  default     = null
}

variable "create_cloudwatch_log_group" {
  type        = bool
  description = "Manage the CloudWatch log groups for exported logs"
  default     = true
}

variable "cloudwatch_log_group_retention_in_days" {
  type        = number
  description = "Retention in days of the exported log groups"
  default     = 30
}

variable "copy_tags_to_snapshot" {
  type        = bool
  description = "Copy cluster tags to snapshots"
  default     = true
}

variable "auto_minor_version_upgrade" {
  type        = bool
  description = "Apply minor engine upgrades automatically on instances"
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Tags to be applied to the resources"
  default     = {}
}

variable "enable_scheduler" {
  type        = bool
  description = "Create the EventBridge Scheduler IAM role and stop/start schedules. Requires at least one entry in `cron_schedules`. The role name is `RDSSchedulerRole<Title(db_identifier)>-role`, so `db_identifier` must be 43 characters or fewer"
  default     = false
}

variable "cron_schedules" {
  type = list(object({
    name                = string
    schedule_expression = string
    action              = string
    description         = string
  }))
  description = "Cluster stop/start schedules. Aurora restarts a stopped cluster automatically after 7 days, and a stop fails while a writer or reader is not in the available state"
  default     = []

  validation {
    condition     = alltrue([for s in var.cron_schedules : contains(["start", "stop"], s.action)])
    error_message = "Action can only be 'start' or 'stop'."
  }
}

variable "scheduler_timezone" {
  type        = string
  description = "Timezone for the schedules"
  default     = "Europe/London"
}
