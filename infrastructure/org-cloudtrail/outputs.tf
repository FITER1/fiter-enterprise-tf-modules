output "trail_arn" {
  description = "ARN of the organization trail. Null when create is false."
  value       = one(aws_cloudtrail.this[*].arn)
}

output "bucket_name" {
  description = "Name of the log bucket. Null when create is false."
  value       = var.create ? module.s3_bucket.s3_bucket_id : null
}

output "bucket_arn" {
  description = "ARN of the log bucket. Null when create is false."
  value       = var.create ? module.s3_bucket.s3_bucket_arn : null
}

output "kms_key_arn" {
  description = "ARN of the KMS key in use, either the module-created key or kms_key_arn. Null when create is false."
  value       = local.kms_key_arn
}

output "config_s3_key_prefix" {
  description = "S3 key prefix AWS Config recorders must use as s3_key_prefix when config_delivery_enabled is true."
  value       = var.create ? local.config_prefix : null
}

output "bucket_policy_json" {
  description = "Rendered bucket policy statements managed by this module, excluding the TLS-only deny. Null when create is false."
  value       = var.create ? local.bucket_policy_json : null
}

output "kms_key_policy_json" {
  description = "Rendered KMS key policy. With kms_key_arn set it is not applied and is meant to be merged into the existing key policy. Null when create is false."
  value       = var.create ? local.key_policy_json : null
}
