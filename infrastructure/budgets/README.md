<!-- BEGIN_TF_DOCS -->
# Budgets Module

Creates an organization-level monthly cost budget, optional per-account budgets and AWS Cost Anomaly Detection. Run it in the management account, where consolidated billing data lives.

## Budgets

- One monthly `COST` budget for the whole organization. `limit_amount` is required and has no default; size it for your environment.
- `account_budgets` adds one monthly `COST` budget per entry, filtered by `LinkedAccount`.
- Every budget uses the same `notifications` (default: 80% ACTUAL and 100% FORECASTED). Each notification is sent to `subscriber_emails` and, when set, `sns_topic_arn`.
- At least one subscriber (email or SNS) is required when `notifications` is non-empty.

## Anomaly detection

When `anomaly_detection_enabled` is true (default) the module creates a `DIMENSIONAL` anomaly monitor on `SERVICE` (unless `anomaly_monitor_arn` is set) and subscriptions that alert when the total anomaly impact is greater than or equal to `anomaly_threshold_usd` (required, no default).

AWS allows exactly one AWS-services monitor per account (non-adjustable quota). Accounts that enabled Cost Explorer on or after 2023-03-27 already have an auto-created `Default-Services-Monitor`; for those, pass its ARN in `anomaly_monitor_arn` (`aws ce get-anomaly-monitors`) so the module reuses it instead of creating a second one. At least one subscriber (email or SNS) is required when anomaly detection is enabled.

Cost Explorer allows the `IMMEDIATE` frequency only for SNS subscribers, and email subscribers only with `DAILY` or `WEEKLY`. The module therefore creates:

- an `IMMEDIATE` subscription to `sns_topic_arn`, when set
- a `DAILY` subscription to `subscriber_emails`, when non-empty

## Prerequisites

- The module does not create an SNS topic. The topic passed in `sns_topic_arn` must allow `budgets.amazonaws.com` and `costalerts.amazonaws.com` to publish.
- Cost Explorer must be enabled in the management account.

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
# Organization budget, one per-account budget and SERVICE anomaly detection, run in the management account.

provider "aws" {
  region = "us-east-1"
}

module "budgets" {
  source = "../"

  limit_amount = 5000

  subscriber_emails = ["finops@example.com"]
  sns_topic_arn     = "arn:aws:sns:us-east-1:111111111111:cost-alerts"

  account_budgets = {
    production = {
      account_id   = "222222222222"
      limit_amount = 3000
    }
  }

  anomaly_threshold_usd = 100

  # Accounts with an auto-created Default-Services-Monitor must reuse it (`aws ce get-anomaly-monitors`).
  # anomaly_monitor_arn = "arn:aws:ce::111111111111:anomalymonitor/00000000-0000-0000-0000-000000000000"

  tags = {
    Environment = "management"
  }
}
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_budgets_budget.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/budgets_budget) | resource |
| [aws_ce_anomaly_monitor.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_monitor) | resource |
| [aws_ce_anomaly_subscription.email](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_subscription) | resource |
| [aws_ce_anomaly_subscription.sns](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_subscription) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_account_budgets"></a> [account\_budgets](#input\_account\_budgets) | Per-account monthly budgets keyed by a short name. Each is filtered by LinkedAccount and uses the shared notifications. `name` defaults to `<name>-<key>`. | <pre>map(object({<br/>    account_id   = string<br/>    limit_amount = number<br/>    name         = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_anomaly_detection_enabled"></a> [anomaly\_detection\_enabled](#input\_anomaly\_detection\_enabled) | Whether to create the SERVICE anomaly monitor (unless `anomaly_monitor_arn` is set) and its subscriptions. Requires at least one subscriber. | `bool` | `true` | no |
| <a name="input_anomaly_monitor_arn"></a> [anomaly\_monitor\_arn](#input\_anomaly\_monitor\_arn) | ARN of an existing AWS-services anomaly monitor (for example `Default-Services-Monitor`) to reuse. When null the module creates one; AWS allows only one per account. | `string` | `null` | no |
| <a name="input_anomaly_threshold_usd"></a> [anomaly\_threshold\_usd](#input\_anomaly\_threshold\_usd) | Absolute total anomaly impact in USD at or above which an alert is sent. Required when anomaly\_detection\_enabled is true. | `number` | `null` | no |
| <a name="input_create"></a> [create](#input\_create) | Whether to create any resources. | `bool` | `true` | no |
| <a name="input_limit_amount"></a> [limit\_amount](#input\_limit\_amount) | Monthly cost limit of the organization budget, in `limit_unit`. Required; size it for your environment. | `number` | n/a | yes |
| <a name="input_limit_unit"></a> [limit\_unit](#input\_limit\_unit) | Currency unit of every budget limit. | `string` | `"USD"` | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the organization budget. Also the prefix for per-account budgets, the anomaly monitor and anomaly subscriptions. | `string` | `"organization-monthly"` | no |
| <a name="input_notifications"></a> [notifications](#input\_notifications) | Notifications applied to every budget. Each is sent to `subscriber_emails` and `sns_topic_arn`. | <pre>list(object({<br/>    threshold           = number<br/>    threshold_type      = string<br/>    notification_type   = string<br/>    comparison_operator = optional(string, "GREATER_THAN")<br/>  }))</pre> | <pre>[<br/>  {<br/>    "notification_type": "ACTUAL",<br/>    "threshold": 80,<br/>    "threshold_type": "PERCENTAGE"<br/>  },<br/>  {<br/>    "notification_type": "FORECASTED",<br/>    "threshold": 100,<br/>    "threshold_type": "PERCENTAGE"<br/>  }<br/>]</pre> | no |
| <a name="input_sns_topic_arn"></a> [sns\_topic\_arn](#input\_sns\_topic\_arn) | Existing SNS topic that also receives budget notifications and immediate anomaly alerts. The module does not create a topic. | `string` | `null` | no |
| <a name="input_subscriber_emails"></a> [subscriber\_emails](#input\_subscriber\_emails) | Email addresses that receive budget notifications and daily anomaly summaries. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all taggable resources. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_anomaly_monitor_arn"></a> [anomaly\_monitor\_arn](#output\_anomaly\_monitor\_arn) | Effective anomaly monitor ARN: `anomaly_monitor_arn` when set, else the monitor the module creates, or null when anomaly detection is off. |
| <a name="output_anomaly_subscription_arns"></a> [anomaly\_subscription\_arns](#output\_anomaly\_subscription\_arns) | Map of anomaly subscription ARNs keyed by `sns` and `email`; only the created subscriptions are present. |
| <a name="output_budget_ids"></a> [budget\_ids](#output\_budget\_ids) | Map of budget key to budget ID. The organization budget has the key `organization`. |
| <a name="output_budget_names"></a> [budget\_names](#output\_budget\_names) | Map of budget key to budget name. The organization budget has the key `organization`. |
<!-- END_TF_DOCS -->