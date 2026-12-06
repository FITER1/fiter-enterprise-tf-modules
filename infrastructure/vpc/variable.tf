variable "customer" {
  type        = string
  description = "(Required) Name of Customer. ex: Fiter"
}

variable "environment" {
  type        = string
  description = "(Required) Environment e.g Dev, Stg, Prod"
}

variable "vpc_cidr" {
  type        = string
  description = "(Required) VPC Cidr"
}

variable "common_tags" {
  type        = map(any)
  description = "(Required) Resource Tag"
}

variable "enable_nat_gateway" {
  type        = bool
  description = "(Optional) Should be true if you want to provision NAT Gateways for each of your private networks"
  default     = true
}

variable "single_nat_gateway" {
  type        = bool
  description = "(Optional) Should be true if you want to provision a single shared NAT Gateway across all of your private networks"
  default     = true
}

variable "enable_karpenter_autoscaler" {
  type        = bool
  description = "Enabled Karpenter Autoscaler"
  default     = true
}

variable "enable_network_endpoints" {
  type        = bool
  description = "Enable VPC Endpoints for the cluster"
  default     = false
}

variable "vpc_interface_endpoints" {
  type        = list(string)
  description = "List of Services to create VPC interface Endpoints. Used for Private Clusters"
  default     = []
}

variable "vpc_gateway_endpoints" {
  type        = list(string)
  description = "List of Services to create VPC Gateway Endpoints. Used for Private Clusters"
  default     = []
}

variable "vpc_endpoint_subnet_type" {
  type        = string
  description = "(Optional) Subnet tier for interface endpoints: private or intra. intra requires create_intra_subnets"
  default     = "private"

  validation {
    condition     = contains(["private", "intra"], var.vpc_endpoint_subnet_type) && (var.vpc_endpoint_subnet_type != "intra" || var.create_intra_subnets)
    error_message = "vpc_endpoint_subnet_type must be private or intra; intra requires create_intra_subnets."
  }
}

variable "vpc_endpoints_security_group_name_prefix" {
  type        = string
  description = "(Optional) Name prefix for the VPC endpoints security group. Defaults to <vpc name>-endpoints-"
  default     = null
}

variable "az_count" {
  type        = number
  description = "(Optional) Number of Availability Zones to spread the public, private and database subnet tiers across"
  default     = 3
  nullable    = false

  validation {
    condition     = var.az_count >= 1 && var.az_count == floor(var.az_count)
    error_message = "az_count must be an integer greater than or equal to 1."
  }
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "(Optional) Explicit CIDR blocks for public subnets, one per AZ. When null, CIDRs are computed from the VPC CIDR"
  default     = null

  validation {
    condition     = try(length(var.public_subnet_cidrs) == var.az_count, true)
    error_message = "public_subnet_cidrs must contain exactly one CIDR per AZ (az_count)."
  }

  validation {
    condition     = var.public_subnet_cidrs != null || var.az_count <= 3
    error_message = "public_subnet_cidrs must be set when az_count is above 3; the computed layout only fits 3 AZs."
  }
}

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "(Optional) Explicit CIDR blocks for private subnets, one per AZ. When null, CIDRs are computed from the VPC CIDR"
  default     = null

  validation {
    condition     = try(length(var.private_subnet_cidrs) == var.az_count, true)
    error_message = "private_subnet_cidrs must contain exactly one CIDR per AZ (az_count)."
  }

  validation {
    condition     = var.private_subnet_cidrs != null || var.az_count <= 3
    error_message = "private_subnet_cidrs must be set when az_count is above 3; the computed layout only fits 3 AZs."
  }
}

variable "database_subnet_cidrs" {
  type        = list(string)
  description = "(Optional) Explicit CIDR blocks for isolated database subnets, one per AZ. When null or empty, no database subnets are created"
  default     = null

  validation {
    condition     = try(length(var.database_subnet_cidrs) == 0 || length(var.database_subnet_cidrs) == var.az_count, true)
    error_message = "database_subnet_cidrs must be empty or contain exactly one CIDR per AZ (az_count)."
  }
}

variable "one_nat_gateway_per_az" {
  type        = bool
  description = "(Optional) Provision a NAT Gateway in each Availability Zone instead of a single shared one. Takes precedence over single_nat_gateway"
  default     = false
}

variable "enable_flow_log" {
  type        = bool
  description = "(Optional) Enable VPC Flow Logs delivered to CloudWatch Logs (log group and IAM role are created by this module)"
  default     = false
}

variable "flow_log_retention_in_days" {
  type        = number
  description = "(Optional) Retention period in days for the VPC Flow Logs CloudWatch log group"
  default     = null
}

variable "flow_log_traffic_type" {
  type        = string
  description = "(Optional) Type of traffic to capture in the flow log: ACCEPT, REJECT or ALL"
  default     = "ALL"

  validation {
    condition     = contains(["ACCEPT", "REJECT", "ALL"], var.flow_log_traffic_type)
    error_message = "flow_log_traffic_type must be ACCEPT, REJECT or ALL."
  }
}

variable "name" {
  type        = string
  description = "(Optional) VPC name. Defaults to <customer>-<environment>-vpc"
  default     = null
}

variable "create_intra_subnets" {
  type        = bool
  description = "(Optional) Create intra subnets and their route table"
  default     = true
}

variable "map_public_ip_on_launch" {
  type        = bool
  description = "(Optional) Auto-assign public IPs to instances launched in public subnets"
  default     = false
}

variable "manage_default_network_acl" {
  type        = bool
  description = "(Optional) Adopt and manage the VPC default network ACL"
  default     = true
}

variable "manage_default_route_table" {
  type        = bool
  description = "(Optional) Adopt and manage the VPC default route table"
  default     = true
}

variable "public_subnet_extra_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for public subnets; overrides module tags on key collision"
  default     = {}
}

variable "private_subnet_extra_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for private subnets; overrides module tags on key collision"
  default     = {}
}

variable "vpc_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the VPC"
  default     = {}
}

variable "igw_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the internet gateway"
  default     = {}
}

variable "nat_gateway_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the NAT gateways"
  default     = {}
}

variable "nat_eip_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the NAT elastic IPs"
  default     = {}
}

variable "public_route_table_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the public route table"
  default     = {}
}

variable "private_route_table_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the private route tables"
  default     = {}
}

variable "default_security_group_tags" {
  type        = map(string)
  description = "(Optional) Additional tags for the default security group"
  default     = {}
}
