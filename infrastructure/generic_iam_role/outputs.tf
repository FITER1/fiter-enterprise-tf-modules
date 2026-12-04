output "arn" {
  value       = aws_iam_role.generic_role.arn
  description = "Role ARN"
}

output "name" {
  value       = aws_iam_role.generic_role.name
  description = "Role name"
}
