locals {
  name                        = "fineract"
  aws_region                  = "us-east-2"
  vpc_id                      = "vpc-0123456789abcdef0"
  acm_certificate_arn         = "arn:aws:acm:us-east-2:111111111111:certificate/00000000-0000-0000-0000-000000000000"
  image                       = "registry.example.com/fineract:latest"
  database_host               = "db.example.internal"
  subnet_tags                 = { Environment = "example" }
  db_credentials_secret_name  = "example/fineract-db"
  master_password_secret_name = "example/fineract-master"
  master_password_secret_key  = "password"
}

provider "aws" {
  region = local.aws_region
}

locals {
  env = {
    FINERACT_INSECURE_HTTP_CLIENT                             = true
    FINERACT_SERVER_PORT                                      = 8080
    FINERACT_SERVER_SSL_ENABLED                               = false
    FINERACT_CONTENT_FILESYSTEM_ENABLED                       = false
    FINERACT_CONTENT_S3_ENABLED                               = false
    TZ                                                        = "UTC"
    "fineract.allowJobs"                                      = false
    FINERACT_USER                                             = 1000
    FINERACT_GROUP                                            = 1000
    FINERACT_HIKARI_MINIMUM_IDLE                              = 3
    FINERACT_HIKARI_MAXIMUM_POOL_SIZE                         = 10
    FINERACT_HIKARI_IDLE_TIMEOUT                              = 60000
    FINERACT_HIKARI_CONNECTION_TIMEOUT                        = 20000
    FINERACT_HIKARI_TEST_QUERY                                = "SELECT 1"
    FINERACT_HIKARI_AUTO_COMMIT                               = true
    FINERACT_HIKARI_DS_PROPERTIES_CACHE_PREP_STMTS            = true
    FINERACT_HIKARI_DS_PROPERTIES_PREP_STMT_CACHE_SIZE        = 250
    FINERACT_HIKARI_DS_PROPERTIES_PREP_STMT_CACHE_SQL_LIMIT   = 2048
    FINERACT_HIKARI_DS_PROPERTIES_USE_SERVER_PREP_STMTS       = true
    FINERACT_HIKARI_DS_PROPERTIES_USE_LOCAL_SESSION_STATE     = true
    FINERACT_HIKARI_DS_PROPERTIES_REWRITE_BATCHED_STATEMENTS  = true
    FINERACT_HIKARI_DS_PROPERTIES_CACHE_RESULT_SET_METADATA   = true
    FINERACT_HIKARI_DS_PROPERTIES_CACHE_SERVER_CONFIGURATION  = true
    FINERACT_HIKARI_DS_PROPERTIES_ELIDE_SET_AUTO_COMMITS      = true
    FINERACT_HIKARI_DS_PROPERTIES_MAINTAIN_TIME_STATS         = false
    FINERACT_HIKARI_DS_PROPERTIES_LOG_SLOW_QUERIES            = true
    FINERACT_HIKARI_DS_PROPERTIES_DUMP_QUERIES_IN_EXCEPTION   = true
    FINERACT_DEFAULT_TENANTDB_CONN_PARAMS                     = ""
    FINERACT_DEFAULT_TENANTDB_TIMEZONE                        = "Asia/Kolkata"
    FINERACT_DEFAULT_TENANTDB_IDENTIFIER                      = "default"
    FINERACT_DEFAULT_TENANTDB_DESCRIPTION                     = "Default Demo Tenant"
    FINERACT_MANAGEMENT_ENDPOINT_WEB_EXPOSURE_INCLUDE         = "health,info,prometheus"
    FINERACT_MANAGEMENT_METRICS_TAGS_APPLICATION              = "fineract"
    FINERACT_REMOTE_JOB_MESSAGE_HANDLER_SPRING_EVENTS_ENABLED = false
    OTEL_SERVICE_NAME                                         = "fineract"
    JAVA_TOOL_OPTIONS                                         = "-XX:MinRAMPercentage=25 -XX:MaxRAMPercentage=80 -XX:TieredStopAtLevel=1 -XX:+UseContainerSupport -XX:+UseStringDeduplication"

  }

  instances = {
    reader = {
      enabled                           = false
      replicas                          = 1
      memory                            = 2048
      cpu                               = 1024
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    writer = {
      enabled                           = true
      replicas                          = 1
      memory                            = 2048
      cpu                               = 1024
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    batchworker = {
      enabled                           = false
      replicas                          = 1
      memory                            = 2048
      cpu                               = 1024
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    batchmanager = {
      enabled                           = false
      replicas                          = 1
      memory                            = 2048
      cpu                               = 1024
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    migration = {
      enabled = false
      memory  = 2048
      cpu     = 1024
      env     = {}
    }
  }
}

data "aws_vpc" "selected" {
  id = local.vpc_id
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [local.vpc_id]
  }

  tags = merge({ type = "public" }, local.subnet_tags)
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [local.vpc_id]
  }

  tags = merge({ type = "private" }, local.subnet_tags)
}

data "aws_secretsmanager_secret" "db_credentials" {
  name = local.db_credentials_secret_name
}

data "aws_secretsmanager_secret" "master_password" {
  name = local.master_password_secret_name
}

data "aws_iam_policy_document" "fineract_secrets" {
  statement {
    actions = [
      "secretsmanager:GetSecretValue"
    ]
    resources = [
      data.aws_secretsmanager_secret.db_credentials.arn,
      data.aws_secretsmanager_secret.master_password.arn,
    ]
  }
}

resource "aws_iam_policy" "fineract_secrets" {
  name        = "${local.name}-fineract-secrets"
  description = "Policy to allow Fineract tasks to access secrets in AWS Secrets Manager"
  policy      = data.aws_iam_policy_document.fineract_secrets.json
}

module "ecs_cluster" {
  source  = "terraform-aws-modules/ecs/aws"
  version = "6.9.0"

  cluster_name = local.name

  cluster_setting = [
    {
      name  = "containerInsights"
      value = "enabled"
    }
  ]
}

module "fineract_ecs" {
  source = "../"

  name               = local.name
  aws_region         = local.aws_region
  vpc_id             = local.vpc_id
  public_subnet_ids  = data.aws_subnets.public.ids
  private_subnet_ids = data.aws_subnets.private.ids
  ecs_cluster_arn    = module.ecs_cluster.cluster_arn

  enable_https        = true
  acm_certificate_arn = local.acm_certificate_arn
  image               = local.image
  database_host       = local.database_host
  database_engine     = "mysql"
  database_port       = 3306
  task_execution_role_policy_arns = {
    FineractSecretsAccessPolicy = aws_iam_policy.fineract_secrets.arn
  }

  fineract_tenant_db         = "fineract_tenants"
  fineract_default_tenant_db = "fineract_default"
  fineract_default_tenant    = "default"
  healthcheck_path           = "/fineract-provider/actuator/health"

  instances = local.instances
  env       = local.env
  secrets = {
    FINERACT_DEFAULT_TENANTDB_MASTER_PASSWORD = { arn = data.aws_secretsmanager_secret.master_password.arn, key = local.master_password_secret_key }
    FINERACT_HIKARI_USERNAME                  = { arn = data.aws_secretsmanager_secret.db_credentials.arn, key = "username" }
    FINERACT_HIKARI_PASSWORD                  = { arn = data.aws_secretsmanager_secret.db_credentials.arn, key = "password" }
    FINERACT_DEFAULT_TENANTDB_UID             = { arn = data.aws_secretsmanager_secret.db_credentials.arn, key = "username" }
    FINERACT_DEFAULT_TENANTDB_PWD             = { arn = data.aws_secretsmanager_secret.db_credentials.arn, key = "password" }
  }
}
