locals {
  tags = merge({
    Name    = var.db_identifier
    OwnedBy = "Terraform"
  }, var.tags)


  instance_common = {
    ca_cert_identifier                    = var.ca_cert_identifier
    auto_minor_version_upgrade            = var.auto_minor_version_upgrade
    performance_insights_enabled          = var.performance_insights_enabled
    performance_insights_retention_period = var.performance_insights_enabled ? var.performance_insights_retention_period : null
    performance_insights_kms_key_id       = var.performance_insights_enabled ? var.performance_insights_kms_key_id : null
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
