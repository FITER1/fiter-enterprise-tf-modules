resource "aws_iam_role" "app" {
  name               = "app"
  assume_role_policy = "{}"
}

resource "aws_secretsmanager_secret" "admin" {
  name = "admin"
}

resource "aws_secretsmanager_secret" "previous" {
  name = "previous"
}

resource "aws_wafv2_web_acl" "alb" {
  name  = "alb"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = false
    metric_name                = "alb"
    sampled_requests_enabled   = false
  }
}

module "under_test" {
  source = "../.."

  enable_admin_password_rotation     = true
  enable_admin_password_previous     = true
  admin_password_secret_arn          = aws_secretsmanager_secret.admin.arn
  admin_password_previous_secret_arn = aws_secretsmanager_secret.previous.arn

  allow_insecure_http     = true
  name                    = "fineract"
  aws_region              = "us-east-1"
  vpc_id                  = "vpc-12345678"
  public_subnet_ids       = ["subnet-11111111", "subnet-22222222"]
  private_subnet_ids      = ["subnet-33333333", "subnet-44444444"]
  ecs_cluster_arn         = "arn:aws:ecs:us-east-1:123456789012:cluster/fineract"
  image                   = "apache/fineract:latest"
  database_host           = "db.example"
  database_engine         = "postgresql"
  database_port           = 5432
  fineract_tenant_db      = "fineract_tenants"
  fineract_default_tenant = "default"
  env                     = {}
  healthcheck_path        = "/fineract-provider/actuator/health"
  create_task_role        = false
  task_role_arn           = aws_iam_role.app.arn
  enable_execute_command  = true
  associate_waf           = true
  waf_web_acl_arn         = aws_wafv2_web_acl.alb.arn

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
      enabled = true
      memory  = 2048
      cpu     = 1024
      env     = {}
    }
  }
}
