# Regional WAFv2 web ACL with managed rule groups, rate limiting and CloudWatch logging.

module "waf" {
  source = "../"

  name = "example-customer-dev"

  managed_rule_groups = [
    {
      name           = "AWSManagedRulesCommonRuleSet"
      priority       = 10
      excluded_rules = ["SizeRestrictions_BODY"]
    },
    {
      name     = "AWSManagedRulesKnownBadInputsRuleSet"
      priority = 20
    },
    {
      name            = "AWSManagedRulesAmazonIpReputationList"
      priority        = 30
      override_action = "count"
    },
  ]

  rate_limit            = 2000
  enable_logging        = true
  log_retention_in_days = 90

  tags = {
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

output "web_acl_arn" {
  value = module.waf.web_acl_arn
}
