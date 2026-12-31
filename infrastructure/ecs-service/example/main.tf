provider "aws" {
  region = "us-east-2"
}

# Existing cluster and network; replace with your own.
locals {
  vpc_id          = "vpc-0123456789abcdef0"
  public_subnets  = ["subnet-11111111", "subnet-22222222"]
  private_subnets = ["subnet-33333333", "subnet-44444444"]
  ecs_cluster_arn = "arn:aws:ecs:us-east-2:111111111111:cluster/example"
}

resource "aws_sns_topic" "alarms" {
  name = "webapp-alarms"
}

module "fineract" {
  source = "../../fineract-ecs"

  name                    = "fineract"
  aws_region              = "us-east-2"
  vpc_id                  = local.vpc_id
  public_subnet_ids       = local.public_subnets
  private_subnet_ids      = local.private_subnets
  ecs_cluster_arn         = local.ecs_cluster_arn
  image                   = "apache/fineract:latest"
  database_host           = "db.example.internal"
  healthcheck_path        = "/fineract-provider/actuator/health"
  allow_insecure_http     = true
  database_engine         = "postgresql"
  database_port           = 5432
  fineract_tenant_db      = "fineract_tenants"
  fineract_default_tenant = "default"
  env                     = {}

  instances = {
    reader = {
      enabled                           = false
      replicas                          = 1
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    writer = {
      cpu                               = 1024
      enabled                           = true
      replicas                          = 1
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    batchworker = {
      cpu                               = 1024
      enabled                           = false
      replicas                          = 1
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 1
      targetCPUUtilizationPercentage    = 90
      targetMemoryUtilizationPercentage = 90
      env                               = {}
    }
    batchmanager = {
      cpu                               = 1024
      enabled                           = false
      replicas                          = 1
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

module "webapp" {
  source = "../"

  name                   = "webapp"
  aws_region             = "us-east-2"
  cluster_arn            = module.fineract.ecs_cluster_arn
  vpc_id                 = local.vpc_id
  subnet_ids             = local.private_subnets
  alb_listener_arn       = module.fineract.alb_listener_arn
  alb_security_group_id  = module.fineract.alb_security_group_id
  image                  = "openmf/web-app:latest"
  container_port         = 80
  path_patterns          = ["/*"]
  listener_rule_priority = 100
  health_check_path      = "/"
  alarm_actions          = [aws_sns_topic.alarms.arn]

  environment = {
    FINERACT_API_URL = "http://${module.fineract.alb_dns_name}"
  }
}
