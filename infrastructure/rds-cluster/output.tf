output "cluster_endpoint" {
  description = "Writer endpoint of the cluster"
  value       = module.aurora.cluster_endpoint
}

output "cluster_reader_endpoint" {
  description = "Reader endpoint of the cluster (resolves to the writer when no reader exists)"
  value       = module.aurora.cluster_reader_endpoint
}

output "cluster_identifier" {
  description = "Cluster identifier"
  value       = module.aurora.cluster_id
}

output "cluster_port" {
  description = "Cluster port"
  value       = module.aurora.cluster_port
}

output "admin_secret_arn" {
  description = "ARN of the managed master user secret in AWS Secrets Manager"
  value       = try(module.aurora.cluster_master_user_secret[0].secret_arn, null)
}

output "security_group_id" {
  description = "Security group ID of the cluster"
  value       = module.aurora.security_group_id
}

output "writer_instance_identifier" {
  description = "Identifier of the instance keyed `writer` (may be the reader after a failover)"
  value       = module.aurora.cluster_instances["writer"].identifier
}
