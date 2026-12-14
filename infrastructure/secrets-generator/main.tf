/**
 * # Secrets Generator Module
 * This Terraform module is responsible for generating secrets for the infrastructure.
 * It is designed to be reusable and can be integrated into various parts of the infrastructure
 * to ensure that secrets are consistently and securely generated.
 * 
 * The module will output the generated secrets which can be used in other parts of your infrastructure.
 *
*/

data "aws_caller_identity" "current" {}

locals {
  secret_readers = length(var.secret_reader_arns) == 0 ? ["arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"] : var.secret_reader_arns

  strong_secrets = { for k, v in var.secrets : k => v if v.policy == "strong" }
  strong_passwords = {
    for k, v in local.strong_secrets : k => join("", [
      for i in range(v.passwordLength) :
      i % 2 == 0 ? substr(random_string.strong_upper_digit[k].result, floor(i / 2), 1) : substr(random_string.strong_lower_special[k].result, floor(i / 2), 1)
    ])
  }
}

resource "random_string" "strong_upper_digit" {
  for_each = local.strong_secrets

  length      = ceil(each.value.passwordLength / 2)
  lower       = false
  special     = false
  min_upper   = 1
  min_numeric = 1
  keepers     = { generation = each.value.generation }
}

resource "random_string" "strong_lower_special" {
  for_each = local.strong_secrets

  length           = floor(each.value.passwordLength / 2)
  upper            = false
  numeric          = false
  min_lower        = 1
  min_special      = 1
  override_special = "!#%*+-=?@^"
  keepers          = { generation = each.value.generation }
}

module "secrets_manager" {
  for_each = var.secrets
  source   = "terraform-aws-modules/secrets-manager/aws"
  version  = "~> 2.0"

  # Secret
  name                    = "${coalesce(var.path_prefix, "kubernetes/${var.clustername}")}/${each.key}"
  description             = "Generated ${each.key} Secret"
  recovery_window_in_days = 7

  # Policy
  create_policy       = true
  block_public_policy = true
  policy_statements = {
    read = {
      sid = "AllowAccountRead"
      principals = [{
        type        = "AWS"
        identifiers = local.secret_readers
      }]
      actions   = ["secretsmanager:GetSecretValue"]
      resources = ["*"]
    }
  }

  # Version
  create_random_password           = each.value.policy != "strong"
  secret_string                    = each.value.policy == "strong" ? sensitive(local.strong_passwords[each.key]) : null
  random_password_length           = each.value.passwordLength
  random_password_override_special = each.value.overridesSpecialChar

  tags = var.common_tags
}
