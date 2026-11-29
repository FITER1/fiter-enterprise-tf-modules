# Baseline in an org-managed workload account, and a standalone account running its own GuardDuty, Security Hub and Access Analyzer.

provider "aws" {
  region = "eu-west-1"
}

module "security_baseline" {
  source = "../"

  mode = "org"

  config_bucket_name = "example-org-trail-bucket"
  config_kms_key_arn = "arn:aws:kms:eu-west-1:111111111111:key/00000000-0000-0000-0000-000000000000"
}

module "standalone_security" {
  source = "../"

  mode = "account"

  config_bucket_name            = "example-org-trail-bucket"
  include_global_resource_types = false

  tags = {
    Environment = "production"
  }
}
