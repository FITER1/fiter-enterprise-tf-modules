output "secret" {
  description = "Name of Generated Secret"
  value = {
    for key, secret in module.secrets_manager : key => secret.secret_name
  }
}

output "secret_arn" {
  description = "ARN of Generated Secret"
  value = {
    for key, secret in module.secrets_manager : key => (
      var.secrets[key].policy == "strong" ? join("", [secret.secret_arn, substr(secret.secret_version_id, 0, 0)]) : secret.secret_arn
    )
  }
}
