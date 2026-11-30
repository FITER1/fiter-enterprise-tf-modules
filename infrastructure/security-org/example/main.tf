provider "aws" {
  alias  = "management"
  region = "eu-west-1"
}

module "security_org" {
  source = "../"

  providers = {
    aws.management = aws.management
    aws.admin      = aws.management
  }

  securityhub_target_id      = "ou-abcd-12345678"
  securityhub_linked_regions = ["us-east-1"]

  guardduty_features = {
    S3_DATA_EVENTS         = "ALL"
    EKS_AUDIT_LOGS         = "NONE"
    EBS_MALWARE_PROTECTION = "NONE"
    RDS_LOGIN_EVENTS       = "NONE"
    LAMBDA_NETWORK_LOGS    = "NONE"
  }
}
