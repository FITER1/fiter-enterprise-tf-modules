# Attach the built-in SCPs, a Region allowlist and one custom policy to the Workloads OU.

provider "aws" {
  region = "us-east-1"
}

module "scp" {
  source = "../"

  target_ids = ["ou-ab12-cdef3456"]

  exempt_principal_arns = [
    "arn:aws:iam::*:role/OrganizationAccountAccessRole",
    "arn:aws:iam::*:role/security-automation",
  ]

  region_allowlist = true
  allowed_regions  = ["eu-west-1", "us-east-1"]

  custom_policies = {
    deny-iam-users = {
      description = "Deny creation of IAM users."
      content = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Deny"
          Action   = ["iam:CreateUser"]
          Resource = "*"
        }]
      })
    }
  }

  tags = {
    Environment = "management"
  }
}
