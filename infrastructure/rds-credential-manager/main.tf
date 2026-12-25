/**
 * # RDS Credential Manager
 * This Terraform configuration defines a module for managing AWS Lambda functions that handle RDS credential management. 
 * Function can be created as a zip file or as a Docker image. The Generated Credentials are stored in AWS Secrets manager
 * as `${var.environment}/${var.database_identifier}` by default, or `var.secret_path` when set
 *  
 */
data "aws_caller_identity" "current" {}

module "credential_manager" {
  source  = "terraform-aws-modules/lambda/aws"
  version = "~> 8.0"

  create         = true
  create_package = var.function_source == "zip"
  # Rebuild only when the package hash changes; the default timestamp trigger replaces null_resource.archive on every plan.
  trigger_on_package_timestamp = false
  function_name                = "${var.name}-rds-lambda"
  description                  = "Creates Database Users for ${var.name} RDS"

  architectures = ["x86_64"]
  handler       = lookup(local.lambda_type[var.function_source], "handler", local.defaults.handler)
  image_uri     = lookup(local.lambda_type[var.function_source], "image_uri", local.defaults.image_uri)
  runtime       = lookup(local.lambda_type[var.function_source], "runtime", local.defaults.runtime)
  source_path   = lookup(local.lambda_type[var.function_source], "source_path", local.defaults.source_path)
  layers        = lookup(local.lambda_type[var.function_source], "layers", local.defaults.layers)
  package_type  = lookup(local.lambda_type[var.function_source], "package_type", local.defaults.package_type)

  vpc_subnet_ids         = var.subnets
  vpc_security_group_ids = var.security_group_ids
  attach_network_policy  = true
  timeout                = var.timeout

  cloudwatch_logs_retention_in_days = var.cloudwatch_logs_retention_in_days

  environment_variables = merge(
    {
      ADMIN_SECRET_NAME = var.admin_secret_arn
      DB_HOST           = var.database_host
      ADMIN_DB_NAME     = var.database_admin_db
      DB_IDENTIFIER     = var.database_identifier
      DB_PORT           = var.database_port
      SECRET_PATH       = local.secret_path
    },
    var.lambda_environment_variables
  )

  attach_policy_json = true
  policy_json        = data.aws_iam_policy_document.credential_manager_lambda.json

  tags = var.tags
}

data "aws_iam_policy_document" "credential_manager_lambda" {
  statement {
    sid    = "AllowSecretsManager"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
    ]
    resources = [var.admin_secret_arn]
  }

  statement {
    sid    = "AllowSecretsManagerCreate"
    effect = "Allow"
    actions = [
      "secretsmanager:CreateSecret",
      "secretsmanager:ListSecrets",
      "secretsmanager:DescribeSecret",
      "secretsmanager:TagResource",
      "secretsmanager:GetRandomPassword"
    ]
    resources = ["*"]
  }

  statement {
    sid    = "GetSecretUser"
    effect = "Allow"
    actions = [
      "secretsmanager:GetSecretValue",
      "secretsmanager:PutSecretValue",
      "secretsmanager:DeleteSecret"
    ]
    resources = ["arn:aws:secretsmanager:${var.region}:${data.aws_caller_identity.current.account_id}:secret:${local.secret_path}/*"]
  }
}

module "pymysql_layer" {
  source  = "terraform-aws-modules/lambda/aws"
  version = "~> 8.0"

  create                 = var.function_source == "zip"
  create_layer           = var.function_source == "zip"
  layer_name             = "${var.name}-pysql-layer"
  description            = "PythonMySQL Dependency needed for Lambda Function"
  compatible_runtimes    = local.layer_compatible_runtimes[var.engine]
  create_package         = false
  local_existing_package = "${path.module}/layers/${local.lambda_layer[var.engine]}"
}

resource "terraform_data" "wait_for" {
  input = var.wait_for
}

# Invoke for DB Initialization
resource "aws_lambda_invocation" "postgres_init" {
  count = var.engine == "postgres" && var.enable_credential_manager ? 1 : 0

  function_name   = module.credential_manager.lambda_function_arn
  lifecycle_scope = "CREATE_ONLY"
  input = jsonencode({
    "USERNAME"    = "ignore",
    "DATABASES"   = [],
    "DB_INIT"     = "True"
    "DB_OWNER"    = ""
    "ACCESS_TYPE" = "readonly"
  })

  depends_on = [
    terraform_data.wait_for
  ]
}

# Invoke to create users
resource "aws_lambda_invocation" "db_service" {
  for_each = { for value in var.db_service_users : value.user => value }

  function_name   = module.credential_manager.lambda_function_arn
  lifecycle_scope = "CRUD"

  input = jsonencode({
    "USERNAME"    = each.value.user,
    "DATABASES"   = each.value.databases,
    "DB_OWNER"    = each.value.db_owner,
    "DB_INIT"     = "False"
    "ACCESS_TYPE" = each.value.access_type
  })

  depends_on = [
    terraform_data.wait_for,
    aws_lambda_invocation.postgres_init
  ]
}
