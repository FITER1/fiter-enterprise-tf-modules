# Organization trail in the management account, with Config delivery enabled for the member-account recorders.

provider "aws" {
  region = "eu-west-1"
}

module "org_cloudtrail" {
  source = "../"

  name            = "org-trail"
  organization_id = "o-exampleorg1"

  log_retention_days = 2557

  log_transitions = [
    {
      days          = 90
      storage_class = "GLACIER"
    },
  ]

  log_reader_principal_arns = ["arn:aws:iam::123456789012:role/audit-reader"]

  config_delivery_enabled   = true
  config_source_account_ids = ["111111111111", "222222222222"]

  tags = {
    Environment = "management"
  }
}

output "config_delivery_target" {
  description = "Bucket, key and prefix to give each Config recorder."
  value = {
    bucket     = module.org_cloudtrail.bucket_name
    kms_key    = module.org_cloudtrail.kms_key_arn
    key_prefix = module.org_cloudtrail.config_s3_key_prefix
  }
}
