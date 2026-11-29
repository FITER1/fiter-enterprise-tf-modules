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
