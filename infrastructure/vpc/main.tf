/**
 * # AWS VPC Terraform Module
 *
 * This module creates an AWS [VPC](https://aws.amazon.com/vpc/) along with associated networking components.
 *
 * Resources required to support the VPC, such as subnets, NAT gateways, and route tables, are created as part of the module. 
 * Subnets are automatically allocated across Availability Zones (AZs) and tagged for specific roles like public, private, or intra subnets. 
 * NAT Gateway configurations are included to allow secure internet access for private subnets.
 *
 * Additionally, VPC endpoints for services like Secrets Manager are deployed, with security groups managed as part of the module.
 *
 * Optional tiered layout: an explicit `az_count` with per-tier CIDR lists (`public_subnet_cidrs`, `private_subnet_cidrs`, `database_subnet_cidrs`),
 * isolated database subnets, per-AZ NAT gateways (`one_nat_gateway_per_az`), and CloudWatch flow logs (`enable_flow_log`).
 *
 */

data "aws_availability_zones" "available" {}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = local.name
  cidr = var.vpc_cidr

  azs              = local.azs
  private_subnets  = var.private_subnet_cidrs != null ? var.private_subnet_cidrs : [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 4, k)]
  public_subnets   = var.public_subnet_cidrs != null ? var.public_subnet_cidrs : [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 8, k + 48)]
  intra_subnets    = var.create_intra_subnets ? [for k, v in local.azs : cidrsubnet(var.vpc_cidr, 8, k + 52)] : []
  database_subnets = var.database_subnet_cidrs != null ? var.database_subnet_cidrs : []

  create_database_subnet_group           = false
  create_database_subnet_route_table     = true
  create_database_nat_gateway_route      = false
  create_database_internet_gateway_route = false

  enable_nat_gateway = var.enable_nat_gateway
  single_nat_gateway = var.single_nat_gateway && !var.one_nat_gateway_per_az

  enable_flow_log                                 = var.enable_flow_log
  create_flow_log_cloudwatch_log_group            = var.enable_flow_log
  create_flow_log_cloudwatch_iam_role             = var.enable_flow_log
  flow_log_cloudwatch_log_group_retention_in_days = var.flow_log_retention_in_days
  flow_log_traffic_type                           = var.flow_log_traffic_type

  map_public_ip_on_launch    = var.map_public_ip_on_launch
  manage_default_network_acl = var.manage_default_network_acl
  manage_default_route_table = var.manage_default_route_table

  public_subnet_tags = merge({
    "kubernetes.io/role/elb" = 1
    type                     = "public"
  }, var.public_subnet_extra_tags)

  private_subnet_tags = merge(local.private_subnet_tags, var.private_subnet_extra_tags)

  vpc_tags                    = var.vpc_tags
  igw_tags                    = var.igw_tags
  nat_gateway_tags            = var.nat_gateway_tags
  nat_eip_tags                = var.nat_eip_tags
  public_route_table_tags     = var.public_route_table_tags
  private_route_table_tags    = var.private_route_table_tags
  default_security_group_tags = var.default_security_group_tags

  tags = var.common_tags
}


module "endpoints" {
  count                      = var.enable_network_endpoints ? 1 : 0
  source                     = "terraform-aws-modules/vpc/aws//modules/vpc-endpoints"
  version                    = "~> 6.0"
  vpc_id                     = module.vpc.vpc_id
  create_security_group      = true
  subnet_ids                 = var.vpc_endpoint_subnet_type == "intra" ? module.vpc.intra_subnets : module.vpc.private_subnets
  endpoints                  = local.endpoints
  security_group_name_prefix = coalesce(var.vpc_endpoints_security_group_name_prefix, "${local.name}-endpoints-")
  security_group_description = "VPC endpoint security group"
  security_group_rules = {
    ingress_https = {
      description = "HTTPS from VPC"
      cidr_blocks = [var.vpc_cidr]
    }
  }
}
