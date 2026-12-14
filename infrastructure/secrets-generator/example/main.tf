# Generates random secrets and stores them in AWS Secrets Manager.
# Secret ARNs are scoped to the cluster name prefix.

module "secrets" {
  source      = "../"
  clustername = "example-customer-dev" # change to your EKS cluster name
  path_prefix = null                   # optional; defaults to kubernetes/<clustername>, e.g. "ecs/example-customer-dev"

  secret_reader_arns = [
    "arn:aws:iam::123456789012:role/example-customer-dev-external-secrets", # change to your External Secrets operator role ARN
  ]

  secrets = {
    grafana = {
      passwordLength       = 24
      overridesSpecialChar = "!#$%&*()-_=+[]{}<>:?" # special chars to include; omit to use the default set
    }
    app_secret = {} # uses default length (32) and default special chars
    admin_password = {
      policy         = "strong" # upper+lower+digit+special, no adjacent repeats; ignores overridesSpecialChar
      passwordLength = 24       # 12-50 for strong
      generation     = 1        # bump to regenerate
    }
  }

  common_tags = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
