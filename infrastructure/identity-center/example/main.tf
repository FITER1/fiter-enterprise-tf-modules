# Built-in identity store with one admin group, assigned to the production and development accounts.
# Enable the IAM Identity Center organization instance in the management account console first.
# Users are not created here; add them through the users and group_memberships inputs, or set
# identity_source = "external" to resolve groups synced from an identity provider.

provider "aws" {
  region = "us-east-1"
}

module "identity_center" {
  source = "../"

  expected_region = "us-east-1"

  groups = {
    admins = {
      display_name = "platform-admins"
      description  = "Platform administrators"
    }
  }

  account_assignments = [
    { group = "admins", permission_set = "production-admin", account_id = "111111111111" },
    { group = "admins", permission_set = "development-admin", account_id = "222222222222" },
  ]

  tags = {
    Environment = "management"
  }
}
