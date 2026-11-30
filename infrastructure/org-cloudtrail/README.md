<!-- BEGIN_TF_DOCS -->
# Organization CloudTrail Module

Creates the organization-wide CloudTrail trail with its log bucket and KMS key. Run it in the management account.

## What it creates

- One trail with `is_organization_trail`, `is_multi_region_trail`, `include_global_service_events` and `enable_log_file_validation` all enabled, capturing read and write management events. Data events are not enabled.
- A log bucket (`terraform-aws-modules/s3-bucket`) with Block Public Access, versioning, SSE-KMS with the key, bucket-owner-enforced ownership, a TLS-only deny policy, and a lifecycle rule that transitions and expires logs.
- A customer managed KMS key (`terraform-aws-modules/kms`) with rotation enabled, unless `kms_key_arn` is set.

## Prerequisites

- `cloudtrail.amazonaws.com` must have trusted access in the organization (the `organization` module enables it).
- `organization_id` is a required input. Pass a literal or the `organization` module output.
- `log_retention_days` is required and has no default. Retention is a compliance decision and must be made explicitly.

## Bucket and key policies

CloudTrail may write `AWSLogs/<management-account-id>/*` and `AWSLogs/<organization-id>/*` and read the bucket ACL, only when `aws:SourceArn` is the trail ARN and `s3:x-amz-acl` is `bucket-owner-full-control`. The key policy grants the account root full access, lets CloudTrail generate data keys for the trail ARN, and lets principals in the organization decrypt only when they are listed in `log_reader_principal_arns`.

`log_reader_principal_arns` grants KMS decrypt only. A reader in another account also needs read access to the bucket, granted separately in the bucket policy or by the reader's own IAM policy together with a bucket policy statement. A literal `*` entry is rejected.

## S3 Bucket Key

The bucket uses an S3 Bucket Key with SSE-KMS. The identity that creates or updates the trail needs `kms:Decrypt` on the key (see the CloudTrail KMS documentation), so grant it on the key policy or through an IAM policy when that identity is not the account root.

## Bring your own key

With `kms_key_arn` set no key is created. The key policy this module would apply is exposed as the `kms_key_policy_json` output so it can be merged into the existing key policy.

## AWS Config delivery

With `config_delivery_enabled = true` the bucket and the key also accept AWS Config delivery from the accounts listed in `config_source_account_ids` (required and non-empty when delivery is enabled) under the `config/` prefix, so a Config recorder can deliver to this bucket with `s3_key_prefix = "config"`. The scaffolder passes the workload account IDs.

- Bucket: `config.amazonaws.com` may call `s3:GetBucketAcl` and `s3:ListBucket` on the bucket, and `s3:PutObject` on `config/AWSLogs/<account-id>/Config/*` for each listed account with `s3:x-amz-acl = bucket-owner-full-control`, all conditioned on `aws:SourceAccount` being one of the listed accounts.
- Key: `config.amazonaws.com` may call `kms:GenerateDataKey` and `kms:Decrypt`, conditioned on `aws:SourceAccount` being one of the listed accounts.

These are the conditions the AWS Config documentation prescribes for the S3 bucket and KMS key policies. `aws:SourceOrgID` is not used for Config. The grants are made to the `config.amazonaws.com` service principal, not to the `AWSServiceRoleForConfig` role or to each recorder role. A new account must be added to `config_source_account_ids` before its recorder can deliver. See `config_s3_key_prefix` for the prefix to use.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.74.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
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
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_kms"></a> [kms](#module\_kms) | terraform-aws-modules/kms/aws | ~> 4.0 |
| <a name="module_s3_bucket"></a> [s3\_bucket](#module\_s3\_bucket) | terraform-aws-modules/s3-bucket/aws | ~> 5.13 |

## Resources

| Name | Type |
|------|------|
| [aws_cloudtrail.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudtrail) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_bucket_name"></a> [bucket\_name](#input\_bucket\_name) | Name of the log bucket. Defaults to `<name>-logs-<management-account-id>`. | `string` | `null` | no |
| <a name="input_config_delivery_enabled"></a> [config\_delivery\_enabled](#input\_config\_delivery\_enabled) | Allow AWS Config in the accounts listed in config\_source\_account\_ids to deliver to this bucket under the `config/` prefix and use the key. | `bool` | `false` | no |
| <a name="input_config_source_account_ids"></a> [config\_source\_account\_ids](#input\_config\_source\_account\_ids) | 12-digit IDs of the accounts whose AWS Config may deliver to the bucket and use the key (aws:SourceAccount). Required and non-empty when config\_delivery\_enabled is true. | `list(string)` | `[]` | no |
| <a name="input_create"></a> [create](#input\_create) | Master toggle. When false the module plans no resources and outputs are null or empty. | `bool` | `true` | no |
| <a name="input_force_destroy"></a> [force\_destroy](#input\_force\_destroy) | Allow Terraform to delete the log bucket while it still holds objects. Keep false for audit logs. | `bool` | `false` | no |
| <a name="input_kms_deletion_window_in_days"></a> [kms\_deletion\_window\_in\_days](#input\_kms\_deletion\_window\_in\_days) | Waiting period before the module-created KMS key is deleted. | `number` | `30` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | ARN of an existing KMS key to encrypt the trail and bucket. When null the module creates a key. The key policy must grant what the `kms_key_policy_json` output renders. | `string` | `null` | no |
| <a name="input_log_reader_principal_arns"></a> [log\_reader\_principal\_arns](#input\_log\_reader\_principal\_arns) | ARNs (wildcards allowed, but not a bare `*`) of principals in the organization allowed to decrypt the logs. This grants KMS decrypt only: readers in other accounts also need bucket read access. Empty means no decrypt grant beyond the account root. | `list(string)` | `[]` | no |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Days after which log objects expire. Required, no default: retention is a compliance decision. | `number` | n/a | yes |
| <a name="input_log_transitions"></a> [log\_transitions](#input\_log\_transitions) | Storage class transitions applied to log objects. | <pre>list(object({<br/>    days          = number<br/>    storage_class = string<br/>  }))</pre> | <pre>[<br/>  {<br/>    "days": 90,<br/>    "storage_class": "GLACIER"<br/>  }<br/>]</pre> | no |
| <a name="input_name"></a> [name](#input\_name) | Name of the trail. Also the prefix of the default bucket name and the KMS alias. | `string` | n/a | yes |
| <a name="input_noncurrent_version_expiration_days"></a> [noncurrent\_version\_expiration\_days](#input\_noncurrent\_version\_expiration\_days) | Days after which noncurrent object versions expire. | `number` | `30` | no |
| <a name="input_organization_id"></a> [organization\_id](#input\_organization\_id) | ID of the AWS Organization (o-xxxxxxxxxx). Pass a literal or the organization module output. Used for the delivery prefix and the aws:PrincipalOrgID condition. | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every taggable resource. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_bucket_arn"></a> [bucket\_arn](#output\_bucket\_arn) | ARN of the log bucket. Null when create is false. |
| <a name="output_bucket_name"></a> [bucket\_name](#output\_bucket\_name) | Name of the log bucket. Null when create is false. |
| <a name="output_bucket_policy_json"></a> [bucket\_policy\_json](#output\_bucket\_policy\_json) | Rendered bucket policy statements managed by this module, excluding the TLS-only deny. Null when create is false. |
| <a name="output_config_s3_key_prefix"></a> [config\_s3\_key\_prefix](#output\_config\_s3\_key\_prefix) | S3 key prefix AWS Config recorders must use as s3\_key\_prefix when config\_delivery\_enabled is true. |
| <a name="output_kms_key_arn"></a> [kms\_key\_arn](#output\_kms\_key\_arn) | ARN of the KMS key in use, either the module-created key or kms\_key\_arn. Null when create is false. |
| <a name="output_kms_key_policy_json"></a> [kms\_key\_policy\_json](#output\_kms\_key\_policy\_json) | Rendered KMS key policy. With kms\_key\_arn set it is not applied and is meant to be merged into the existing key policy. Null when create is false. |
| <a name="output_trail_arn"></a> [trail\_arn](#output\_trail\_arn) | ARN of the organization trail. Null when create is false. |
<!-- END_TF_DOCS -->