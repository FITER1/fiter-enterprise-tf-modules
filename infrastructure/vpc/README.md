<!-- BEGIN_TF_DOCS -->
# AWS VPC Terraform Module

This module creates an AWS [VPC](https://aws.amazon.com/vpc/) along with associated networking components.

Resources required to support the VPC, such as subnets, NAT gateways, and route tables, are created as part of the module.
Subnets are automatically allocated across Availability Zones (AZs) and tagged for specific roles like public, private, or intra subnets.
NAT Gateway configurations are included to allow secure internet access for private subnets.

Additionally, VPC endpoints for services like Secrets Manager are deployed, with security groups managed as part of the module.

Optional tiered layout: an explicit `az_count` with per-tier CIDR lists (`public_subnet_cidrs`, `private_subnet_cidrs`, `database_subnet_cidrs`),
isolated database subnets, per-AZ NAT gateways (`one_nat_gateway_per_az`), and CloudWatch flow logs (`enable_flow_log`).

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# Default — 3 AZs, computed CIDRs, single shared NAT gateway

module "vpc" {
  source      = "../"
  environment = "dev"
  customer    = "example-customer" # change to your customer/project name
  vpc_cidr    = "10.0.0.0/16"
  common_tags = {
    Name        = "example-customer-dev"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

# Two-AZ tiered layout — explicit CIDRs per tier, isolated database subnets,
# per-AZ NAT gateways and CloudWatch flow logs

module "vpc_tiered" {
  source      = "../"
  environment = "dev"
  customer    = "example-customer-tiered"
  vpc_cidr    = "10.10.0.0/16"
  az_count    = 2

  public_subnet_cidrs   = ["10.10.0.0/24", "10.10.1.0/24"]
  private_subnet_cidrs  = ["10.10.10.0/24", "10.10.11.0/24"]
  database_subnet_cidrs = ["10.10.20.0/24", "10.10.21.0/24"]

  one_nat_gateway_per_az     = true
  enable_flow_log            = true
  flow_log_retention_in_days = 365

  common_tags = {
    Name        = "example-customer-tiered-dev"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_endpoints"></a> [endpoints](#module\_endpoints) | terraform-aws-modules/vpc/aws//modules/vpc-endpoints | ~> 6.0 |
| <a name="module_vpc"></a> [vpc](#module\_vpc) | terraform-aws-modules/vpc/aws | ~> 6.0 |

## Resources

| Name | Type |
|------|------|
| [aws_availability_zones.available](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/availability_zones) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_az_count"></a> [az\_count](#input\_az\_count) | (Optional) Number of Availability Zones to spread the public, private and database subnet tiers across | `number` | `3` | no |
| <a name="input_common_tags"></a> [common\_tags](#input\_common\_tags) | (Required) Resource Tag | `map(any)` | n/a | yes |
| <a name="input_create_intra_subnets"></a> [create\_intra\_subnets](#input\_create\_intra\_subnets) | (Optional) Create intra subnets and their route table | `bool` | `true` | no |
| <a name="input_customer"></a> [customer](#input\_customer) | (Required) Name of Customer. ex: Fiter | `string` | n/a | yes |
| <a name="input_database_subnet_cidrs"></a> [database\_subnet\_cidrs](#input\_database\_subnet\_cidrs) | (Optional) Explicit CIDR blocks for isolated database subnets, one per AZ. When null or empty, no database subnets are created | `list(string)` | `null` | no |
| <a name="input_default_security_group_tags"></a> [default\_security\_group\_tags](#input\_default\_security\_group\_tags) | (Optional) Additional tags for the default security group | `map(string)` | `{}` | no |
| <a name="input_enable_flow_log"></a> [enable\_flow\_log](#input\_enable\_flow\_log) | (Optional) Enable VPC Flow Logs delivered to CloudWatch Logs (log group and IAM role are created by this module) | `bool` | `false` | no |
| <a name="input_enable_karpenter_autoscaler"></a> [enable\_karpenter\_autoscaler](#input\_enable\_karpenter\_autoscaler) | Enabled Karpenter Autoscaler | `bool` | `true` | no |
| <a name="input_enable_nat_gateway"></a> [enable\_nat\_gateway](#input\_enable\_nat\_gateway) | (Optional) Should be true if you want to provision NAT Gateways for each of your private networks | `bool` | `true` | no |
| <a name="input_enable_network_endpoints"></a> [enable\_network\_endpoints](#input\_enable\_network\_endpoints) | Enable VPC Endpoints for the cluster | `bool` | `false` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | (Required) Environment e.g Dev, Stg, Prod | `string` | n/a | yes |
| <a name="input_flow_log_retention_in_days"></a> [flow\_log\_retention\_in\_days](#input\_flow\_log\_retention\_in\_days) | (Optional) Retention period in days for the VPC Flow Logs CloudWatch log group | `number` | `null` | no |
| <a name="input_flow_log_traffic_type"></a> [flow\_log\_traffic\_type](#input\_flow\_log\_traffic\_type) | (Optional) Type of traffic to capture in the flow log: ACCEPT, REJECT or ALL | `string` | `"ALL"` | no |
| <a name="input_igw_tags"></a> [igw\_tags](#input\_igw\_tags) | (Optional) Additional tags for the internet gateway | `map(string)` | `{}` | no |
| <a name="input_manage_default_network_acl"></a> [manage\_default\_network\_acl](#input\_manage\_default\_network\_acl) | (Optional) Adopt and manage the VPC default network ACL | `bool` | `true` | no |
| <a name="input_manage_default_route_table"></a> [manage\_default\_route\_table](#input\_manage\_default\_route\_table) | (Optional) Adopt and manage the VPC default route table | `bool` | `true` | no |
| <a name="input_map_public_ip_on_launch"></a> [map\_public\_ip\_on\_launch](#input\_map\_public\_ip\_on\_launch) | (Optional) Auto-assign public IPs to instances launched in public subnets | `bool` | `false` | no |
| <a name="input_name"></a> [name](#input\_name) | (Optional) VPC name. Defaults to <customer>-<environment>-vpc | `string` | `null` | no |
| <a name="input_nat_eip_tags"></a> [nat\_eip\_tags](#input\_nat\_eip\_tags) | (Optional) Additional tags for the NAT elastic IPs | `map(string)` | `{}` | no |
| <a name="input_nat_gateway_tags"></a> [nat\_gateway\_tags](#input\_nat\_gateway\_tags) | (Optional) Additional tags for the NAT gateways | `map(string)` | `{}` | no |
| <a name="input_one_nat_gateway_per_az"></a> [one\_nat\_gateway\_per\_az](#input\_one\_nat\_gateway\_per\_az) | (Optional) Provision a NAT Gateway in each Availability Zone instead of a single shared one. Takes precedence over single\_nat\_gateway | `bool` | `false` | no |
| <a name="input_private_route_table_tags"></a> [private\_route\_table\_tags](#input\_private\_route\_table\_tags) | (Optional) Additional tags for the private route tables | `map(string)` | `{}` | no |
| <a name="input_private_subnet_cidrs"></a> [private\_subnet\_cidrs](#input\_private\_subnet\_cidrs) | (Optional) Explicit CIDR blocks for private subnets, one per AZ. When null, CIDRs are computed from the VPC CIDR | `list(string)` | `null` | no |
| <a name="input_private_subnet_extra_tags"></a> [private\_subnet\_extra\_tags](#input\_private\_subnet\_extra\_tags) | (Optional) Additional tags for private subnets; overrides module tags on key collision | `map(string)` | `{}` | no |
| <a name="input_public_route_table_tags"></a> [public\_route\_table\_tags](#input\_public\_route\_table\_tags) | (Optional) Additional tags for the public route table | `map(string)` | `{}` | no |
| <a name="input_public_subnet_cidrs"></a> [public\_subnet\_cidrs](#input\_public\_subnet\_cidrs) | (Optional) Explicit CIDR blocks for public subnets, one per AZ. When null, CIDRs are computed from the VPC CIDR | `list(string)` | `null` | no |
| <a name="input_public_subnet_extra_tags"></a> [public\_subnet\_extra\_tags](#input\_public\_subnet\_extra\_tags) | (Optional) Additional tags for public subnets; overrides module tags on key collision | `map(string)` | `{}` | no |
| <a name="input_single_nat_gateway"></a> [single\_nat\_gateway](#input\_single\_nat\_gateway) | (Optional) Should be true if you want to provision a single shared NAT Gateway across all of your private networks | `bool` | `true` | no |
| <a name="input_vpc_cidr"></a> [vpc\_cidr](#input\_vpc\_cidr) | (Required) VPC Cidr | `string` | n/a | yes |
| <a name="input_vpc_endpoint_subnet_type"></a> [vpc\_endpoint\_subnet\_type](#input\_vpc\_endpoint\_subnet\_type) | (Optional) Subnet tier for interface endpoints: private or intra. intra requires create\_intra\_subnets | `string` | `"private"` | no |
| <a name="input_vpc_endpoints_security_group_name_prefix"></a> [vpc\_endpoints\_security\_group\_name\_prefix](#input\_vpc\_endpoints\_security\_group\_name\_prefix) | (Optional) Name prefix for the VPC endpoints security group. Defaults to <vpc name>-endpoints- | `string` | `null` | no |
| <a name="input_vpc_gateway_endpoints"></a> [vpc\_gateway\_endpoints](#input\_vpc\_gateway\_endpoints) | List of Services to create VPC Gateway Endpoints. Used for Private Clusters | `list(string)` | `[]` | no |
| <a name="input_vpc_interface_endpoints"></a> [vpc\_interface\_endpoints](#input\_vpc\_interface\_endpoints) | List of Services to create VPC interface Endpoints. Used for Private Clusters | `list(string)` | `[]` | no |
| <a name="input_vpc_tags"></a> [vpc\_tags](#input\_vpc\_tags) | (Optional) Additional tags for the VPC | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_azs"></a> [azs](#output\_azs) | A list of availability zones specified as argument to this module |
| <a name="output_database_route_table_ids"></a> [database\_route\_table\_ids](#output\_database\_route\_table\_ids) | Route Table ID's for the Database subnets (falls back to the private route tables when no database tier is used) |
| <a name="output_database_subnets"></a> [database\_subnets](#output\_database\_subnets) | List of IDs of database subnets (empty when no database tier is used) |
| <a name="output_intra_subnets"></a> [intra\_subnets](#output\_intra\_subnets) | Subnet ID for intra subnets |
| <a name="output_nat_public_ips"></a> [nat\_public\_ips](#output\_nat\_public\_ips) | Public IPs of the NAT Gateways |
| <a name="output_private_route_table_ids"></a> [private\_route\_table\_ids](#output\_private\_route\_table\_ids) | Route Table ID's for the Private subnet |
| <a name="output_private_subnets"></a> [private\_subnets](#output\_private\_subnets) | List of IDs of private subnets |
| <a name="output_public_route_table_ids"></a> [public\_route\_table\_ids](#output\_public\_route\_table\_ids) | Route Table ID's for the Public subnets |
| <a name="output_public_subnets"></a> [public\_subnets](#output\_public\_subnets) | List of IDs of public subnets |
| <a name="output_vpc_cidr_block"></a> [vpc\_cidr\_block](#output\_vpc\_cidr\_block) | The CIDR block of the VPC |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | The ID of the VPC |
<!-- END_TF_DOCS -->