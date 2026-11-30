/**
 * # Organization CloudTrail Module
 *
 * Creates the organization-wide CloudTrail trail with its log bucket and KMS key. Run it in the management account.
 *
 * ## What it creates
 *
 * - One trail with `is_organization_trail`, `is_multi_region_trail`, `include_global_service_events` and `enable_log_file_validation` all enabled, capturing read and write management events. Data events are not enabled.
 * - A log bucket (`terraform-aws-modules/s3-bucket`) with Block Public Access, versioning, SSE-KMS with the key, bucket-owner-enforced ownership, a TLS-only deny policy, and a lifecycle rule that transitions and expires logs.
 * - A customer managed KMS key (`terraform-aws-modules/kms`) with rotation enabled, unless `kms_key_arn` is set.
 *
 * ## Prerequisites
 *
 * - `cloudtrail.amazonaws.com` must have trusted access in the organization (the `organization` module enables it).
 * - `organization_id` is a required input. Pass a literal or the `organization` module output.
 * - `log_retention_days` is required and has no default. Retention is a compliance decision and must be made explicitly.
 *
 * ## Bucket and key policies
 *
 * CloudTrail may write `AWSLogs/<management-account-id>/*` and `AWSLogs/<organization-id>/*` and read the bucket ACL, only when `aws:SourceArn` is the trail ARN and `s3:x-amz-acl` is `bucket-owner-full-control`. The key policy grants the account root full access, lets CloudTrail generate data keys for the trail ARN, and lets principals in the organization decrypt only when they are listed in `log_reader_principal_arns`.
 *
 * `log_reader_principal_arns` grants KMS decrypt only. A reader in another account also needs read access to the bucket, granted separately in the bucket policy or by the reader's own IAM policy together with a bucket policy statement. A literal `*` entry is rejected.
 *
 * ## S3 Bucket Key
 *
 * The bucket uses an S3 Bucket Key with SSE-KMS. The identity that creates or updates the trail needs `kms:Decrypt` on the key (see the CloudTrail KMS documentation), so grant it on the key policy or through an IAM policy when that identity is not the account root.
 *
 * ## Bring your own key
 *
 * With `kms_key_arn` set no key is created. The key policy this module would apply is exposed as the `kms_key_policy_json` output so it can be merged into the existing key policy.
 *
 * ## AWS Config delivery
 *
 * With `config_delivery_enabled = true` the bucket and the key also accept AWS Config delivery from the accounts listed in `config_source_account_ids` (required and non-empty when delivery is enabled) under the `config/` prefix, so a Config recorder can deliver to this bucket with `s3_key_prefix = "config"`. The scaffolder passes the workload account IDs.
 *
 * - Bucket: `config.amazonaws.com` may call `s3:GetBucketAcl` and `s3:ListBucket` on the bucket, and `s3:PutObject` on `config/AWSLogs/<account-id>/Config/*` for each listed account with `s3:x-amz-acl = bucket-owner-full-control`, all conditioned on `aws:SourceAccount` being one of the listed accounts.
 * - Key: `config.amazonaws.com` may call `kms:GenerateDataKey` and `kms:Decrypt`, conditioned on `aws:SourceAccount` being one of the listed accounts.
 *
 * These are the conditions the AWS Config documentation prescribes for the S3 bucket and KMS key policies. `aws:SourceOrgID` is not used for Config. The grants are made to the `config.amazonaws.com` service principal, not to the `AWSServiceRoleForConfig` role or to each recorder role. A new account must be added to `config_source_account_ids` before its recorder can deliver. See `config_s3_key_prefix` for the prefix to use.
 */

data "aws_caller_identity" "current" {
  count = var.create ? 1 : 0
}

data "aws_partition" "current" {
  count = var.create ? 1 : 0
}

data "aws_region" "current" {
  count = var.create ? 1 : 0
}

locals {
  create_key = var.create && var.kms_key_arn == null

  account_id = try(data.aws_caller_identity.current[0].account_id, "")
  partition  = try(data.aws_partition.current[0].partition, "")
  region     = try(data.aws_region.current[0].region, "")

  bucket_name = coalesce(var.bucket_name, "${var.name}-logs-${local.account_id}")
  bucket_arn  = "arn:${local.partition}:s3:::${local.bucket_name}"
  trail_arn   = "arn:${local.partition}:cloudtrail:${local.region}:${local.account_id}:trail/${var.name}"
  root_arn    = "arn:${local.partition}:iam::${local.account_id}:root"

  config_prefix = "config"

  bucket_statements = concat(
    [
      {
        Sid       = "AWSCloudTrailAclCheck"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:GetBucketAcl"
        Resource  = local.bucket_arn
        Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
      },
      {
        Sid       = "AWSCloudTrailWrite"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource = [
          "${local.bucket_arn}/AWSLogs/${local.account_id}/*",
          "${local.bucket_arn}/AWSLogs/${var.organization_id}/*",
        ]
        Condition = {
          StringEquals = {
            "aws:SourceArn" = local.trail_arn
            "s3:x-amz-acl"  = "bucket-owner-full-control"
          }
        }
      },
    ],
    [for s in [
      {
        Sid       = "AWSConfigBucketPermissionsCheck"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = ["s3:GetBucketAcl", "s3:ListBucket"]
        Resource  = local.bucket_arn
        Condition = { StringEquals = { "aws:SourceAccount" = var.config_source_account_ids } }
      },
      {
        Sid       = "AWSConfigBucketDelivery"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = "s3:PutObject"
        Resource  = [for a in var.config_source_account_ids : "${local.bucket_arn}/${local.config_prefix}/AWSLogs/${a}/Config/*"]
        Condition = {
          StringEquals = {
            "aws:SourceAccount" = var.config_source_account_ids
            "s3:x-amz-acl"      = "bucket-owner-full-control"
          }
        }
      },
    ] : s if var.config_delivery_enabled],
  )

  bucket_policy_json = jsonencode({
    Version   = "2012-10-17"
    Statement = local.bucket_statements
  })

  key_statements = concat(
    [
      {
        Sid       = "EnableAccountRootAdmin"
        Effect    = "Allow"
        Principal = { AWS = local.root_arn }
        Action    = "kms:*"
        Resource  = "*"
      },
      {
        Sid       = "AllowCloudTrailGenerateDataKey"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:GenerateDataKey*"
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:SourceArn" = local.trail_arn }
          StringLike   = { "kms:EncryptionContext:aws:cloudtrail:arn" = "arn:${local.partition}:cloudtrail:*:${local.account_id}:trail/*" }
        }
      },
      {
        Sid       = "AllowCloudTrailDescribeKey"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:DescribeKey"
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
      },
      {
        Sid       = "AllowCloudTrailDecryptTrail"
        Effect    = "Allow"
        Principal = { Service = "cloudtrail.amazonaws.com" }
        Action    = "kms:Decrypt"
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceArn" = local.trail_arn } }
      },
    ],
    [for s in [
      {
        Sid       = "AllowLogReadersDecrypt"
        Effect    = "Allow"
        Principal = { AWS = "*" }
        Action    = "kms:Decrypt"
        Resource  = "*"
        Condition = {
          StringEquals = { "aws:PrincipalOrgID" = var.organization_id }
          ArnLike      = { "aws:PrincipalArn" = var.log_reader_principal_arns }
        }
      },
    ] : s if length(var.log_reader_principal_arns) > 0],
    [for s in [
      {
        Sid       = "AllowConfigDelivery"
        Effect    = "Allow"
        Principal = { Service = "config.amazonaws.com" }
        Action    = ["kms:GenerateDataKey", "kms:Decrypt"]
        Resource  = "*"
        Condition = { StringEquals = { "aws:SourceAccount" = var.config_source_account_ids } }
      },
    ] : s if var.config_delivery_enabled],
  )

  key_policy_json = jsonencode({
    Version   = "2012-10-17"
    Statement = local.key_statements
  })
}

module "kms" {
  source  = "terraform-aws-modules/kms/aws"
  version = "~> 4.0"

  create = local.create_key

  description             = "Encrypts the ${var.name} organization trail logs"
  enable_key_rotation     = true
  enable_default_policy   = false
  deletion_window_in_days = var.kms_deletion_window_in_days
  policy                  = local.key_policy_json
  aliases                 = ["cloudtrail/${var.name}"]

  tags = var.tags
}

locals {
  kms_key_arn = var.create ? coalesce(var.kms_key_arn, module.kms.key_arn) : null
}

module "s3_bucket" {
  source  = "terraform-aws-modules/s3-bucket/aws"
  version = "~> 5.13"

  create_bucket = var.create
  bucket        = local.bucket_name
  force_destroy = var.force_destroy

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  control_object_ownership = true
  object_ownership         = "BucketOwnerEnforced"

  versioning = {
    enabled = true
  }

  server_side_encryption_configuration = {
    rule = {
      bucket_key_enabled = true
      apply_server_side_encryption_by_default = {
        sse_algorithm     = "aws:kms"
        kms_master_key_id = local.kms_key_arn
      }
    }
  }

  attach_deny_insecure_transport_policy = true
  attach_policy                         = true
  policy                                = local.bucket_policy_json

  lifecycle_rule = [
    {
      id                                     = "log-retention"
      enabled                                = true
      filter                                 = {}
      abort_incomplete_multipart_upload_days = 7
      transition                             = var.log_transitions
      expiration                             = { days = var.log_retention_days }
      noncurrent_version_expiration          = { noncurrent_days = var.noncurrent_version_expiration_days }
    },
  ]

  tags = var.tags
}

resource "aws_cloudtrail" "this" {
  count = var.create ? 1 : 0

  name                          = var.name
  s3_bucket_name                = module.s3_bucket.s3_bucket_id
  kms_key_id                    = local.kms_key_arn
  is_organization_trail         = true
  is_multi_region_trail         = true
  include_global_service_events = true
  enable_log_file_validation    = true
  enable_logging                = true

  event_selector {
    read_write_type           = "All"
    include_management_events = true
  }

  tags = var.tags

  depends_on = [module.s3_bucket, module.kms]
}
