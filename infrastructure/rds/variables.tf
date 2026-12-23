variable "rds_family" {
  description = "RDS family like mysql, aurora with version"
  default     = "mysql8.0"
}

variable "major_engine_version" {
  description = "Major engine verison of rds"
  default     = "8.0"
  type        = string
}

variable "username" {
  description = "Username for the root account of db"
  type        = string
  default     = null
}

variable "engine_version" {
  description = "Major engine verison of rds"
  default     = "8.0.23"
  type        = string
}

variable "initial_db_name" {
  description = "Name of the db created initially"
  type        = string
  default     = null
}

variable "db_storage_size" {
  description = "Size of RDS storage in GB"
  default     = "50"
  type        = number
}
variable "max_allocated_storage" {
  description = "Upper limit in GB for RDS storage autoscaling, greater than db_storage_size; 0 disables autoscaling"
  default     = 0
  type        = number

  validation {
    condition     = var.max_allocated_storage >= 0
    error_message = "max_allocated_storage must be 0 (disabled) or a size in GB above db_storage_size."
  }
}
variable "instance_class" {
  description = "Instance type for the cluster eg. db.t2.large"
  type        = string
}

variable "rds_db_delete_protection" {
  type        = bool
  description = "Whether aws rds/aurora database should have delete protection enabled"
  default     = true
}

variable "cloudwatch_logs_names" {
  description = "Name of log groups which logs to get"
  default     = ["audit", "error", "general"]
}

variable "cloudwatch_log_group_retention_in_days" {
  description = "The number of days to retain CloudWatch logs for the DB instance"
  type        = number
  default     = 7
}

variable "create_cloudwatch_log_group" {
  description = "Determines whether a CloudWatch log group is created for each enabled_cloudwatch_logs_exports"
  type        = bool
  default     = false
}

variable "maintenance_window" {
  description = "Time at which maintainance should take place"
  default     = "Mon:00:00-Mon:03:00"
  type        = string
}

variable "backup_window" {
  description = "Time duration for backup"
  default     = "03:00-06:00"
}

variable "create_monitoring_role" {
  description = "Flag to create monitoring role"
  default     = false
  type        = bool
}


variable "monitoring_interval" {
  description = "Interval of monitoring"
  type        = number
  default     = 0
}

variable "engine" {
  description = "The database engine to use"
  default     = "mysql"
  validation {
    condition     = contains(["mysql", "postgres"], var.engine)
    error_message = "Object can Contain the Following postgres or mysql"
  }
}

variable "backup_retention_period" {
  type        = number
  default     = 15
  description = "Number of Days to store Automated backup"
}

variable "manage_master_user_password" {
  description = "Set to true to allow RDS to manage the master user password in Secrets Manager"
  default     = true
  type        = bool
}

variable "db_identifier" {
  type        = string
  description = "Name of Database Identifier"
  validation {
    condition     = can(regex("^[0-9A-Za-z-]+$", var.db_identifier))
    error_message = "Username should only contain numbers, letters and underscores. Only Alphanumeric values and - are allowed"
  }
}

variable "vpc_id" {
  description = "VPC ID From VPC Module"
  type        = string
}

variable "vpc_cidr_block" {
  description = "VPC CIDR Block to Allow Connections to the Database"
  type        = string
}

variable "allow_vpc_cidr_ingress" {
  description = "Whether to allow ingress to the database from the entire VPC CIDR block"
  type        = bool
  default     = true
}

variable "egress_cidr_ipv4" {
  description = "IPv4 CIDR allowed for all-protocol egress from the database security group"
  type        = string
  default     = "0.0.0.0/0"

  validation {
    condition     = can(cidrhost(var.egress_cidr_ipv4, 0))
    error_message = "egress_cidr_ipv4 must be a valid IPv4 CIDR."
  }
}

variable "rds_subnets" {
  description = "VPC Subnets to Deploy RDS In"
  type        = list(string)
}

variable "disable_rds_public_access" {
  description = "Turn Off Public RDS Access"
  type        = bool
  default     = false
}

variable "allowed_cidrs" {
  description = "Allowed Cidrs in the Database"
  type = list(object({
    name        = string
    ip          = string
    description = string
    port        = optional(string, null)
  }))
  default = []
}

variable "allowed_security_group_ids" {
  description = "Security group IDs allowed to connect to the database; one ingress rule per ID on db_port. Order-sensitive: append new IDs"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.allowed_security_group_ids : can(regex("^sg-[0-9a-f]+$", id))])
    error_message = "Each allowed_security_group_ids entry must be a security group ID (sg-xxxxxxxx)."
  }

  validation {
    condition     = length(distinct(var.allowed_security_group_ids)) == length(var.allowed_security_group_ids)
    error_message = "allowed_security_group_ids must not contain duplicates."
  }
}

variable "db_port" {
  description = "Database Port to Use"
  type        = number
  default     = 3306
}

variable "encrypt_db_storage" {
  description = "Enable Storage Encryption"
  type        = bool
  default     = true
}

variable "storage_type" {
  description = "Storage Type"
  default     = null
  type        = string
}

variable "iops" {
  type        = number
  description = "IOPS to Provision"
  default     = null
}

variable "ca_cert_identifier" {
  default     = "rds-ca-rsa2048-g1"
  description = "See Certificate Authority on RDS Page"
  type        = string
}

variable "performance_insights_enabled" {
  default     = false
  description = "Enable Performance Insights"
  type        = bool
}

variable "performance_insights_retention_period" {
  default     = 0
  description = "Performance Insights Retention days"
  type        = number
}

variable "apply_immediately" {
  description = "Specifies whether any database modifications are applied immediately, or during the next maintenance window"
  type        = bool
  default     = false
}

variable "read_replica" {
  default     = false
  description = "Enable Read Replicas for Database"
  type        = bool
}

variable "cron_schedules" {
  description = "List of cron schedules to create"
  type = list(object({
    name                = string
    schedule_expression = string
    action              = string
    description         = string
  }))

  validation {
    condition = alltrue([
      for schedule in var.cron_schedules : contains(["start", "stop"], schedule.action)
    ])
    error_message = "Action can only be 'start' or 'stop'."
  }
  default = []
}

variable "replicate_source_db" {
  description = "Specifies that this resource is a Replicate database, and to use this value as the source database. This correlates to the identifier of another Amazon RDS Database to replicate"
  type        = string
  default     = null
}

variable "scheduler_timezone" {
  description = "Timezone for the scheduler"
  type        = string
  default     = "Europe/London"
}

variable "region" {
  description = "Region to deploy the resources"
  type        = string
  default     = "eu-west-2"
}

variable "environment" {
  description = "Environment to deploy the resources"
  type        = string
  default     = null
}

variable "snapshot_name" {
  type        = string
  description = "Name of DB to be snapshot"
  default     = null
}

variable "enable_multi_az" {
  type        = bool
  description = "Enable Multi-AZ Cluster"
  default     = false
}

variable "tags" {
  default     = {}
  description = "Expose Tags field"
  type        = map(any)
}

variable "allow_major_version_upgrade" {
  type        = bool
  description = "Allow Major Version Upgrade for RDS Instance"
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip the final DB snapshot on destroy"
  type        = bool
  default     = true
}

variable "final_snapshot_identifier_prefix" {
  description = "Prefix for the final snapshot identifier (upstream appends <identifier>-<random hex>)"
  type        = string
  default     = "final"
}

variable "option_group_skip_destroy" {
  type        = bool
  description = "Skip Destroying Option Group"
  default     = true
}

variable "parameter_group_skip_destroy" {
  type        = bool
  description = "Skip Destroying Parameter Group"
  default     = true
}

variable "security_group_name" {
  type        = string
  description = "Override the RDS security group name. Defaults to `<db_identifier>-rds-sg`"
  default     = null
}

variable "create_db_parameter_group" {
  type        = bool
  description = "Create a DB parameter group. Set false to use `parameter_group_name`"
  default     = true
}

variable "parameter_group_name" {
  type        = string
  description = "Parameter group name. Required (existing group, e.g. `default.mysql8.4`) when `create_db_parameter_group` is false; otherwise the created group name (prefix when `*_use_name_prefix` is true)"
  default     = null
}

variable "create_db_option_group" {
  type        = bool
  description = "Create a DB option group. Set false to use `option_group_name`"
  default     = true
}

variable "option_group_name" {
  type        = string
  description = "Option group name. Required (existing group, e.g. `default:mysql-8-4`) when `create_db_option_group` is false; otherwise the created group name (prefix when `*_use_name_prefix` is true)"
  default     = null
}

variable "enable_scheduler" {
  type        = bool
  description = "Create the EventBridge scheduler IAM role and schedules"
  default     = true
}
