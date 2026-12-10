/**
 * # AWS RDS Aurora Cluster Module
 *
 * Provisioned Aurora (aurora-postgresql or aurora-mysql, engine-derived defaults) cluster on `terraform-aws-modules/rds-aurora/aws`.
 * One writer instance (key `writer`) plus an optional reader (key `reader`) toggled by `reader_enabled`.
 * Aurora Standard storage, managed master password in Secrets Manager, dedicated security group.
 *
 * The cluster security group has no egress rules. Features needing outbound access (`aws_lambda`, `aws_s3` import/export) require egress rules to be added.
 */

module "aurora" {
  source  = "terraform-aws-modules/rds-aurora/aws"
  version = "~> 10.0"

  name            = var.db_identifier
  port            = local.port
  engine          = var.engine
  engine_version  = local.engine_version
  master_username = local.is_restore ? null : local.username
  database_name   = local.is_restore ? null : var.initial_db_name

  allow_major_version_upgrade = var.allow_major_version_upgrade
  storage_type                = var.storage_type
  backtrack_window            = var.backtrack_window
  storage_encrypted           = var.encrypt_db_storage
  kms_key_id                  = var.kms_key_id
  copy_tags_to_snapshot       = var.copy_tags_to_snapshot
  database_insights_mode      = var.database_insights_mode

  cluster_performance_insights_enabled          = local.insights_advanced ? true : null
  cluster_performance_insights_retention_period = local.insights_advanced ? 465 : null
  cluster_performance_insights_kms_key_id       = local.insights_advanced ? var.performance_insights_kms_key_id : null

  snapshot_identifier      = var.snapshot_identifier
  restore_to_point_in_time = var.restore_to_point_in_time

  instances = {
    for k, v in local.instances : k => merge(v, {
      publicly_accessible = !var.disable_rds_public_access
    })
  }

  manage_master_user_password = var.manage_master_user_password

  vpc_id                 = var.vpc_id
  create_db_subnet_group = true
  subnets                = var.subnets

  create_security_group        = true
  security_group_name          = coalesce(var.security_group_name, "${var.db_identifier}-rds-sg")
  security_group_ingress_rules = local.security_group_ingress_rules

  cluster_parameter_group = {
    name            = var.db_identifier
    use_name_prefix = false
    description     = "Cluster parameter group for ${var.db_identifier}"
    family          = local.rds_family
    parameters      = var.cluster_parameters
  }

  backup_retention_period      = var.backup_retention_period
  preferred_backup_window      = var.backup_window
  preferred_maintenance_window = var.maintenance_window
  skip_final_snapshot          = var.skip_final_snapshot
  final_snapshot_identifier    = var.skip_final_snapshot ? null : "${var.final_snapshot_identifier_prefix}-${var.db_identifier}-${random_id.final_snapshot.hex}"
  deletion_protection          = var.rds_db_delete_protection
  apply_immediately            = var.apply_immediately

  enabled_cloudwatch_logs_exports = local.logs_exports

  create_cloudwatch_log_group            = var.create_cloudwatch_log_group
  cloudwatch_log_group_retention_in_days = var.cloudwatch_log_group_retention_in_days

  create_monitoring_role = var.create_monitoring_role
  iam_role_name          = "${var.db_identifier}RDSMonitoringRole"

  tags = local.tags
}

resource "random_id" "final_snapshot" {
  byte_length = 4
  keepers = {
    db_identifier = var.db_identifier
  }

  lifecycle {
    precondition {
      condition     = var.monitoring_interval == 0 || var.create_monitoring_role
      error_message = "monitoring_interval > 0 requires create_monitoring_role = true"
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "self" {
  count = var.allow_self_ingress ? 1 : 0

  security_group_id            = module.aurora.security_group_id
  referenced_security_group_id = module.aurora.security_group_id
  description                  = "Access from ${var.db_identifier}-rds-sg"
  ip_protocol                  = "tcp"
  from_port                    = local.port
  to_port                      = local.port
  tags                         = local.tags
}
