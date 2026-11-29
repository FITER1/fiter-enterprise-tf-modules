<!-- BEGIN_TF_DOCS -->
# WAF Module

Regional WAFv2 web ACL with AWS managed rule groups, an optional rate-based rule and optional CloudWatch logging.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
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
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_wafv2_web_acl.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl) | resource |
| [aws_wafv2_web_acl_logging_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/wafv2_web_acl_logging_configuration) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_description"></a> [description](#input\_description) | Description of the web ACL. | `string` | `null` | no |
| <a name="input_enable_logging"></a> [enable\_logging](#input\_enable\_logging) | Send web ACL logs to a CloudWatch log group named aws-waf-logs-<name>. | `bool` | `false` | no |
| <a name="input_log_retention_in_days"></a> [log\_retention\_in\_days](#input\_log\_retention\_in\_days) | Retention of the WAF log group when enable\_logging is true. | `number` | `30` | no |
| <a name="input_managed_rule_groups"></a> [managed\_rule\_groups](#input\_managed\_rule\_groups) | AWS managed rule groups attached to the web ACL. override\_action 'none' enforces the group's actions, 'count' only counts matches. excluded\_rules are set to count (the AWS provider v6 replacement for excluded\_rule); rule\_action\_overrides[].action is one of allow, block, count. | <pre>list(object({<br/>    name                  = string<br/>    vendor_name           = optional(string, "AWS")<br/>    priority              = number<br/>    override_action       = optional(string, "none")<br/>    excluded_rules        = optional(list(string), [])<br/>    rule_action_overrides = optional(list(object({ name = string, action = string })), [])<br/>  }))</pre> | <pre>[<br/>  {<br/>    "excluded_rules": [<br/>      "SizeRestrictions_BODY"<br/>    ],<br/>    "name": "AWSManagedRulesCommonRuleSet",<br/>    "priority": 10<br/>  },<br/>  {<br/>    "name": "AWSManagedRulesKnownBadInputsRuleSet",<br/>    "priority": 20<br/>  },<br/>  {<br/>    "name": "AWSManagedRulesAmazonIpReputationList",<br/>    "priority": 30<br/>  }<br/>]</pre> | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the web ACL; also used for metric names and the log group suffix. | `string` | n/a | yes |
| <a name="input_rate_limit"></a> [rate\_limit](#input\_rate\_limit) | Requests per 5 minutes per IP before the rate rule triggers. null disables the rule. | `number` | `null` | no |
| <a name="input_rate_limit_action"></a> [rate\_limit\_action](#input\_rate\_limit\_action) | Action when the rate limit is exceeded: block or count. | `string` | `"block"` | no |
| <a name="input_rate_limit_priority"></a> [rate\_limit\_priority](#input\_rate\_limit\_priority) | Priority of the rate rule. null places it after the highest managed rule group priority. | `number` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_web_acl_arn"></a> [web\_acl\_arn](#output\_web\_acl\_arn) | ARN of the web ACL. |
| <a name="output_web_acl_id"></a> [web\_acl\_id](#output\_web\_acl\_id) | ID of the web ACL. |
| <a name="output_web_acl_name"></a> [web\_acl\_name](#output\_web\_acl\_name) | Name of the web ACL. |
<!-- END_TF_DOCS -->