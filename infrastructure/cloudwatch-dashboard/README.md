<!-- BEGIN_TF_DOCS -->
# cloudwatch-dashboard

A CloudWatch dashboard for a Fineract ECS deployment: ALB, per-service ECS and target group health, Aurora, alarm status, an optional webapp row and an optional JVM and Hikari row fed by the `fineract-ecs` app metrics (`enable_app_metrics`).

The JVM and Hikari row uses CloudWatch `SEARCH` expressions over the `service` dimension, so label values such as `area`, `gc`, `pool` and `status` are not hardcoded. Latency is the `Average` of the EMF summary (Sum divided by SampleCount) plus the `_max` series; the collector exports no percentiles.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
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
```

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_dashboard.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_dashboard) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_alarm_arns"></a> [alarm\_arns](#input\_alarm\_arns) | Alarm ARNs shown in the alarm status row. An empty list renders a text placeholder. | `list(string)` | `[]` | no |
| <a name="input_alb_arn_suffix"></a> [alb\_arn\_suffix](#input\_alb\_arn\_suffix) | ARN suffix of the Application Load Balancer (app/NAME/ID), for example the alb\_arn\_suffix output of fineract-ecs. | `string` | n/a | yes |
| <a name="input_app_metrics_namespace"></a> [app\_metrics\_namespace](#input\_app\_metrics\_namespace) | CloudWatch namespace of the fineract-ecs app metrics (Fineract/<name> by default). When set, a JVM and Hikari row is added; null omits it. | `string` | `null` | no |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | AWS region the widgets query. | `string` | n/a | yes |
| <a name="input_cluster_name"></a> [cluster\_name](#input\_cluster\_name) | ECS cluster name. | `string` | n/a | yes |
| <a name="input_db_cluster_identifier"></a> [db\_cluster\_identifier](#input\_db\_cluster\_identifier) | Aurora DB cluster identifier (DBClusterIdentifier dimension). | `string` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Dashboard name. | `string` | n/a | yes |
| <a name="input_services"></a> [services](#input\_services) | Fineract services keyed by label (for example reader, writer). service\_name is the ECS service name; target\_group\_arn\_suffix (optional, from the service\_target\_group\_arn\_suffixes output of fineract-ecs) adds the healthy and unhealthy hosts widget; null omits it. | <pre>map(object({<br/>    service_name            = string<br/>    target_group_arn_suffix = optional(string)<br/>  }))</pre> | n/a | yes |
| <a name="input_webapp"></a> [webapp](#input\_webapp) | Webapp service. When set, a webapp row is added; null omits it. target\_group\_arn\_suffix is optional as for services. | <pre>object({<br/>    service_name            = string<br/>    target_group_arn_suffix = optional(string)<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_dashboard_arn"></a> [dashboard\_arn](#output\_dashboard\_arn) | ARN of the CloudWatch dashboard. |
| <a name="output_dashboard_name"></a> [dashboard\_name](#output\_dashboard\_name) | Name of the CloudWatch dashboard. |
<!-- END_TF_DOCS -->