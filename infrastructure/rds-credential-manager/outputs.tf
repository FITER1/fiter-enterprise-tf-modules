output "service_user_secret_names" {
  description = "Secret name per db_service user, unknown until that user's invocation exists."
  value       = { for u, inv in aws_lambda_invocation.db_service : u => "${local.secret_path}/${u}${substr(inv.id, 0, 0)}" }
}
