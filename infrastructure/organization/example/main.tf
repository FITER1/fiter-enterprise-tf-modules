# Create a new organization with a Workloads OU and two member accounts, and reference an existing one.

provider "aws" {
  region = "us-east-1"
}

module "organization" {
  source = "../"

  mode = "create"

  member_accounts = {
    production = {
      name  = "example-production"
      email = "aws-production@example.com"
    }
    development = {
      name  = "example-development"
      email = "aws-development@example.com"
    }
  }

  tags = {
    Environment = "management"
  }
}

module "existing_organization" {
  source = "../"

  mode = "reference"

  workloads_ou_name = "Workloads"

  account_ids = {
    production  = "111111111111"
    development = "222222222222"
  }
}
