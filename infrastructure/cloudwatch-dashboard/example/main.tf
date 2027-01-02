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

module "dashboard" {
  source = "../"

  name                  = "fineract"
  aws_region            = "us-east-2"
  alb_arn_suffix        = module.fineract.alb_arn_suffix
  cluster_name          = "example"
  db_cluster_identifier = "fineract-aurora"

  services = {
    writer = {
      service_name            = "fineract-writer"
      target_group_arn_suffix = module.fineract.service_target_group_arn_suffixes["writer"]
    }
  }
}
