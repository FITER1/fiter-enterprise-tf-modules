locals {
  tags = merge({
    Name    = var.db_identifier
    OwnedBy = "Terraform"
  }, var.tags)


  engine_defaults = {
    aurora-postgresql = {
      engine_version = "16.13"
      rds_family     = "aurora-postgresql16"
      port           = 5432
      logs_exports   = ["postgresql"]
      username       = "postgres"
    }
    aurora-mysql = {
      engine_version = "8.4.mysql_aurora.8.4.12"
      rds_family     = "aurora-mysql8.4"
      port           = 3306
      logs_exports   = ["audit", "error", "general", "slowquery"]
      username       = "admin"
    }
  }

  defaults       = local.engine_defaults[var.engine]
  engine_version = coalesce(var.engine_version, local.defaults.engine_version)
  rds_family     = coalesce(var.rds_family, local.defaults.rds_family)
  port           = coalesce(var.port, local.defaults.port)
  logs_exports   = coalesce(var.enabled_cloudwatch_logs_exports, local.defaults.logs_exports)
  username       = coalesce(var.username, local.defaults.username)

  is_restore        = var.snapshot_identifier != null || var.restore_to_point_in_time != null
  insights_advanced = var.database_insights_mode == "advanced"
  instance_pi       = var.performance_insights_enabled || local.insights_advanced

  instance_common = {
    ca_cert_identifier                    = var.ca_cert_identifier
    auto_minor_version_upgrade            = var.auto_minor_version_upgrade
    performance_insights_enabled          = local.instance_pi
    performance_insights_retention_period = local.insights_advanced ? 465 : (local.instance_pi ? var.performance_insights_retention_period : null)
    performance_insights_kms_key_id       = local.instance_pi ? var.performance_insights_kms_key_id : null
    monitoring_interval                   = var.monitoring_interval
  }

  # Fixed keys keep the writer's state address stable when the reader flips.
  instances = merge(
    {
      writer = merge(local.instance_common, {
        instance_class = var.instance_class
        promotion_tier = 0
      })
    },
    var.reader_enabled ? {
      reader = merge(local.instance_common, {
        instance_class = coalesce(var.reader_instance_class, var.instance_class)
        promotion_tier = 1
      })
    } : {}
  )

  security_group_ingress_rules = merge(
    { for i, id in var.allowed_security_group_ids : "sg-${i}" => {
      description                  = "Access from ${id}"
      referenced_security_group_id = id
    } },
    { for i, cidr in var.allowed_cidr_blocks : "cidr-${i}" => {
      description = "Access from ${cidr}"
      cidr_ipv4   = cidr
    } },
  )
}
