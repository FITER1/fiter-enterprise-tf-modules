<!-- BEGIN_TF_DOCS -->
# Security Org Module

Organization-wide GuardDuty, Security Hub and IAM Access Analyzer through a delegated administrator.

- Takes two provider aliases: `aws.management` registers the delegated administrator, `aws.admin` holds the admin-side configuration. Pass the same provider twice when the administrator is the management account (default; only valid with `enable_securityhub = false`).
- GuardDuty: organization admin, detector and auto-enable `ALL`. Optional protection plans are an opt-in map that defaults off and drives both the administrator's own detector features and the member auto-enable mode.
- Security Hub: organization admin, home-region finding aggregator and CENTRAL configuration with one AWS Foundational Security Best Practices policy associated to the target root or OU. When enabled, the delegated administrator must not be the management account (AWS rejects central configuration there: https://docs.aws.amazon.com/securityhub/latest/userguide/start-central-configuration.html); a plan-time precondition enforces it.
- Access Analyzer: delegated administrator (skipped for the management account, which cannot be delegated) and an ORGANIZATION analyzer.
- Creates no AWS Config recorder; recorders are per member account.
- Callers see a "Redundant empty provider block" warning: `providers.tf` carries proxy alias blocks so the module validates standalone in CI.

The organization must already trust the guardduty, securityhub and access-analyzer service principals.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws.admin"></a> [aws.admin](#provider\_aws.admin) | ~> 6.0 |
| <a name="provider_aws.management"></a> [aws.management](#provider\_aws.management) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
provider "aws" {
  alias  = "management"
  region = "eu-west-1"
}

provider "aws" {
  alias  = "admin"
  region = "eu-west-1"

  assume_role {
    role_arn = "arn:aws:iam::222222222222:role/OrganizationAccountAccessRole"
  }
}

module "security_org" {
  source = "../"

  providers = {
    aws.management = aws.management
    aws.admin      = aws.admin
  }

  admin_account_id = "222222222222"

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
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_accessanalyzer_analyzer.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/accessanalyzer_analyzer) | resource |
| [aws_guardduty_detector.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_detector) | resource |
| [aws_guardduty_detector_feature.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_detector_feature) | resource |
| [aws_guardduty_organization_admin_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_organization_admin_account) | resource |
| [aws_guardduty_organization_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_organization_configuration) | resource |
| [aws_guardduty_organization_configuration_feature.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_organization_configuration_feature) | resource |
| [aws_organizations_delegated_administrator.access_analyzer](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_delegated_administrator) | resource |
| [aws_securityhub_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_account) | resource |
| [aws_securityhub_configuration_policy.fsbp](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_configuration_policy) | resource |
| [aws_securityhub_configuration_policy_association.fsbp](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_configuration_policy_association) | resource |
| [aws_securityhub_finding_aggregator.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_finding_aggregator) | resource |
| [aws_securityhub_organization_admin_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_organization_admin_account) | resource |
| [aws_securityhub_organization_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_organization_configuration) | resource |
| [aws_caller_identity.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_caller_identity.management](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_access_analyzer_name"></a> [access\_analyzer\_name](#input\_access\_analyzer\_name) | Name of the ORGANIZATION Access Analyzer. | `string` | `"organization-analyzer"` | no |
| <a name="input_admin_account_id"></a> [admin\_account\_id](#input\_admin\_account\_id) | Delegated administrator account ID for GuardDuty, Security Hub and Access Analyzer. Null uses the management account. Must be the account behind the aws.admin provider. | `string` | `null` | no |
| <a name="input_create"></a> [create](#input\_create) | Top-level toggle. When false the module creates no resources. | `bool` | `true` | no |
| <a name="input_enable_access_analyzer"></a> [enable\_access\_analyzer](#input\_enable\_access\_analyzer) | Configure Access Analyzer delegated administration and an ORGANIZATION analyzer. | `bool` | `true` | no |
| <a name="input_enable_guardduty"></a> [enable\_guardduty](#input\_enable\_guardduty) | Configure GuardDuty delegated administration and organization auto-enable. | `bool` | `true` | no |
| <a name="input_enable_securityhub"></a> [enable\_securityhub](#input\_enable\_securityhub) | Configure Security Hub delegated administration with CENTRAL configuration. | `bool` | `true` | no |
| <a name="input_guardduty_features"></a> [guardduty\_features](#input\_guardduty\_features) | Optional GuardDuty protection plans (S3\_DATA\_EVENTS, EKS\_AUDIT\_LOGS, EBS\_MALWARE\_PROTECTION, RDS\_LOGIN\_EVENTS, LAMBDA\_NETWORK\_LOGS) mapped to their organization auto-enable mode (NEW, ALL or NONE). Omitted plans are NONE, so only foundational detection is on by default. | `map(string)` | `{}` | no |
| <a name="input_securityhub_linked_regions"></a> [securityhub\_linked\_regions](#input\_securityhub\_linked\_regions) | Regions linked to the Security Hub finding aggregator in the admin provider's home region. Empty links no regions. | `list(string)` | `[]` | no |
| <a name="input_securityhub_policy_name"></a> [securityhub\_policy\_name](#input\_securityhub\_policy\_name) | Name of the Security Hub configuration policy. | `string` | `"fsbp-baseline"` | no |
| <a name="input_securityhub_target_id"></a> [securityhub\_target\_id](#input\_securityhub\_target\_id) | Organization root ID (r-xxxx) or OU ID (ou-xxxx) the Security Hub configuration policy is associated to. Required when enable\_securityhub is true. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to taggable resources created on the admin provider. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_access_analyzer_arn"></a> [access\_analyzer\_arn](#output\_access\_analyzer\_arn) | ARN of the ORGANIZATION Access Analyzer. |
| <a name="output_admin_account_id"></a> [admin\_account\_id](#output\_admin\_account\_id) | Delegated administrator account ID in effect. |
| <a name="output_guardduty_detector_id"></a> [guardduty\_detector\_id](#output\_guardduty\_detector\_id) | GuardDuty detector ID in the admin account. |
| <a name="output_securityhub_configuration_policy_id"></a> [securityhub\_configuration\_policy\_id](#output\_securityhub\_configuration\_policy\_id) | ID of the Security Hub FSBP configuration policy. |
| <a name="output_securityhub_finding_aggregator_arn"></a> [securityhub\_finding\_aggregator\_arn](#output\_securityhub\_finding\_aggregator\_arn) | ARN of the Security Hub finding aggregator. |
<!-- END_TF_DOCS -->