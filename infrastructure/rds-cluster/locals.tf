locals {
  tags = merge({
    Name    = var.db_identifier
    OwnedBy = "Terraform"
  }, var.tags)

  # Fixed keys keep the writer's state address stable when the reader flips.
  instances = merge(
    {
      writer = {
        instance_class = var.instance_class
        promotion_tier = 0
      }
    },
    var.reader_enabled ? {
      reader = {
        instance_class = coalesce(var.reader_instance_class, var.instance_class)
        promotion_tier = 1
      }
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
