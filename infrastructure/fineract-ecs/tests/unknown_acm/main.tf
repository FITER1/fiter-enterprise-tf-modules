resource "aws_acm_certificate" "alb" {
  domain_name       = "fineract.example.com"
  validation_method = "DNS"
}

module "under_test" {
  source = "../.."

  enable_https            = true
  acm_certificate_arn     = aws_acm_certificate.alb.arn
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

output "listener_port" {
  value = module.under_test.alb_listener_port
}
