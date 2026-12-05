<!-- BEGIN_TF_DOCS -->
# Security Account Module

Applies the per-account security baseline to one member account in one region. Run it with a provider configured for the target account and region.

Use one module instance per account and region. AWS allows a single Config recorder per account and region, and this module creates at most one.

## Modes

- `org`: baseline only. GuardDuty, Security Hub and Access Analyzer are managed organization-wide by the security-org module.
- `account`: baseline plus a GuardDuty detector (foundational detections only by default; the optional features in `guardduty_features` are all disabled unless you set them true), a Security Hub account with the AWS Foundational Security Best Practices standard for the current region, and an ACCOUNT-type IAM Access Analyzer. Each service has its own toggle (`enable_guardduty`, `enable_securityhub`, `enable_access_analyzer`, all default true), so for example a workload account can keep GuardDuty org-managed and run only Security Hub and the analyzer. Security Hub with `enable_config_recorder = false` yields degraded FSBP findings (controls evaluate Config data). Setting a toggle to false on an applied stack destroys that service's resources.
- `none`: baseline only.

## Baseline (every mode, each with its own toggle)

- `enable_config_recorder`: AWS Config recorder recording all supported resource types, a delivery channel to `config_bucket_name` under `config_s3_key_prefix` (optionally encrypted with `config_kms_key_arn`), and recorder status enabled. Global resource types are recorded only when `include_global_resource_types` is true; set it to false outside the home region. `config_bucket_name` is required when the recorder is on.
- `enable_s3_public_access_block`: S3 account-level Block Public Access with all four settings on.
- `enable_ebs_encryption`: EBS encryption by default, with an optional `ebs_default_kms_key_arn`.

## Prerequisites

- The Config bucket (normally the organization trail bucket) must already allow delivery from this account.
- The Config service-linked role `AWSServiceRoleForConfig` must exist. The Config API does not create it. It is referenced by ARN unless `create_config_service_linked_role` is true. Set `create_config_service_linked_role = true` on an account that has never used Config, and leave it false (the default) when the role already exists, because creation fails if it does.

This module creates no AWS Backup resources.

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
# Baseline in an org-managed workload account, a standalone account running its own GuardDuty, Security Hub and Access Analyzer, and a workload account running Security Hub and Access Analyzer with GuardDuty left org-managed.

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

module "workload_account_security" {
  source = "../"

  mode = "account"

  enable_guardduty = false

  config_bucket_name            = "example-org-trail-bucket"
  include_global_resource_types = false
}
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_accessanalyzer_analyzer.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/accessanalyzer_analyzer) | resource |
| [aws_config_configuration_recorder.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/config_configuration_recorder) | resource |
| [aws_config_configuration_recorder_status.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/config_configuration_recorder_status) | resource |
| [aws_config_delivery_channel.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/config_delivery_channel) | resource |
| [aws_ebs_default_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_default_kms_key) | resource |
| [aws_ebs_encryption_by_default.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ebs_encryption_by_default) | resource |
| [aws_guardduty_detector.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_detector) | resource |
| [aws_guardduty_detector_feature.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/guardduty_detector_feature) | resource |
| [aws_iam_service_linked_role.config](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_service_linked_role) | resource |
| [aws_s3_account_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_account_public_access_block) | resource |
| [aws_securityhub_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_account) | resource |
| [aws_securityhub_standards_subscription.fsbp](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/securityhub_standards_subscription) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_access_analyzer_name"></a> [access\_analyzer\_name](#input\_access\_analyzer\_name) | Name of the ACCOUNT-type Access Analyzer created in account mode. | `string` | `"account-analyzer"` | no |
| <a name="input_config_bucket_name"></a> [config\_bucket\_name](#input\_config\_bucket\_name) | S3 bucket that receives Config snapshots and history, normally the organization trail bucket. Required when enable\_config\_recorder is true. | `string` | `null` | no |
| <a name="input_config_delivery_channel_name"></a> [config\_delivery\_channel\_name](#input\_config\_delivery\_channel\_name) | Name of the Config delivery channel. | `string` | `"default"` | no |
| <a name="input_config_kms_key_arn"></a> [config\_kms\_key\_arn](#input\_config\_kms\_key\_arn) | KMS key ARN used by the delivery channel to encrypt objects. Null uses the bucket default. | `string` | `null` | no |
| <a name="input_config_recorder_name"></a> [config\_recorder\_name](#input\_config\_recorder\_name) | Name of the Config recorder. | `string` | `"default"` | no |
| <a name="input_config_s3_key_prefix"></a> [config\_s3\_key\_prefix](#input\_config\_s3\_key\_prefix) | Key prefix for Config delivery in the bucket. | `string` | `"config"` | no |
| <a name="input_create"></a> [create](#input\_create) | Master toggle. When false the module creates no resources and reads no data sources. | `bool` | `true` | no |
| <a name="input_create_config_service_linked_role"></a> [create\_config\_service\_linked\_role](#input\_create\_config\_service\_linked\_role) | Create the AWSServiceRoleForConfig service-linked role. Leave false when it already exists. | `bool` | `false` | no |
| <a name="input_ebs_default_kms_key_arn"></a> [ebs\_default\_kms\_key\_arn](#input\_ebs\_default\_kms\_key\_arn) | KMS key ARN to use as the EBS default key. Null keeps the AWS managed key. | `string` | `null` | no |
| <a name="input_enable_access_analyzer"></a> [enable\_access\_analyzer](#input\_enable\_access\_analyzer) | Create the ACCOUNT-type Access Analyzer. Account mode only. Setting false on an applied stack destroys the analyzer. | `bool` | `true` | no |
| <a name="input_enable_config_recorder"></a> [enable\_config\_recorder](#input\_enable\_config\_recorder) | Create the AWS Config recorder, delivery channel and recorder status. | `bool` | `true` | no |
| <a name="input_enable_ebs_encryption"></a> [enable\_ebs\_encryption](#input\_enable\_ebs\_encryption) | Enable EBS encryption by default in this region. | `bool` | `true` | no |
| <a name="input_enable_guardduty"></a> [enable\_guardduty](#input\_enable\_guardduty) | Create the GuardDuty detector and its features. Account mode only. Setting false on an applied stack destroys the detector and its findings history. | `bool` | `true` | no |
| <a name="input_enable_s3_public_access_block"></a> [enable\_s3\_public\_access\_block](#input\_enable\_s3\_public\_access\_block) | Enable S3 account-level Block Public Access with all four settings on. | `bool` | `true` | no |
| <a name="input_enable_securityhub"></a> [enable\_securityhub](#input\_enable\_securityhub) | Create the Security Hub account and the AWS Foundational Security Best Practices subscription. Account mode only. Setting false on an applied stack destroys the Security Hub account and subscription. | `bool` | `true` | no |
| <a name="input_guardduty_features"></a> [guardduty\_features](#input\_guardduty\_features) | Optional GuardDuty features to enable in account mode, keyed by feature name (S3\_DATA\_EVENTS, EKS\_AUDIT\_LOGS, EBS\_MALWARE\_PROTECTION, RDS\_LOGIN\_EVENTS, LAMBDA\_NETWORK\_LOGS). true enables the feature. Omitted features are disabled, so only foundational detections run by default. Runtime Monitoring is not supported here. | `map(bool)` | `{}` | no |
| <a name="input_include_global_resource_types"></a> [include\_global\_resource\_types](#input\_include\_global\_resource\_types) | Record global resource types such as IAM. Set false in every region except the home region. | `bool` | `true` | no |
| <a name="input_mode"></a> [mode](#input\_mode) | Security service mode. org: baseline only, org-level services come from security-org. account: baseline plus GuardDuty, Security Hub and Access Analyzer in this account, each toggleable via enable\_guardduty, enable\_securityhub and enable\_access\_analyzer. none: baseline only. | `string` | `"org"` | no |
| <a name="input_recording_frequency"></a> [recording\_frequency](#input\_recording\_frequency) | Config recording frequency, CONTINUOUS or DAILY. | `string` | `"CONTINUOUS"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to resources that support them. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_access_analyzer_arn"></a> [access\_analyzer\_arn](#output\_access\_analyzer\_arn) | Access Analyzer ARN. Null unless mode is account and enable\_access\_analyzer is true. |
| <a name="output_config_delivery_channel_name"></a> [config\_delivery\_channel\_name](#output\_config\_delivery\_channel\_name) | Name of the Config delivery channel, or null when it is not created. |
| <a name="output_config_recorder_name"></a> [config\_recorder\_name](#output\_config\_recorder\_name) | Name of the Config recorder, or null when it is not created. |
| <a name="output_guardduty_detector_id"></a> [guardduty\_detector\_id](#output\_guardduty\_detector\_id) | GuardDuty detector ID. Null unless mode is account and enable\_guardduty is true. |
| <a name="output_securityhub_account_id"></a> [securityhub\_account\_id](#output\_securityhub\_account\_id) | Security Hub account ID. Null unless mode is account and enable\_securityhub is true. |
<!-- END_TF_DOCS -->