<!-- BEGIN_TF_DOCS -->
# ecs-service

A generic ECS Fargate service attached to an existing ALB listener (for example the `alb_listener_arn` of `fineract-ecs`) through a path-scoped listener rule. Bring-your-own cluster, VPC, subnets and ALB.

`name` is used verbatim for IAM roles (no `name_prefix`), so keep it within the 64-character IAM role limit. `listener_rule_priority` must be above 50 because `fineract-ecs` reserves 5, 15 and 50.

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
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_container_definition"></a> [container\_definition](#module\_container\_definition) | terraform-aws-modules/ecs/aws//modules/container-definition | 6.9.0 |
| <a name="module_service"></a> [service](#module\_service) | terraform-aws-modules/ecs/aws//modules/service | 6.9.0 |
| <a name="module_task_exec_role"></a> [task\_exec\_role](#module\_task\_exec\_role) | terraform-aws-modules/iam/aws//modules/iam-role | 6.0.1 |

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_cloudwatch_metric_alarm.no_healthy_hosts](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.service](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.target_5xx](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.unhealthy_hosts](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_iam_role_policy.secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_lb_listener_rule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule) | resource |
| [aws_lb_target_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_security_group.tasks](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_security_group_egress_rule.all](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_alarm_5xx_datapoints_to_alarm"></a> [alarm\_5xx\_datapoints\_to\_alarm](#input\_alarm\_5xx\_datapoints\_to\_alarm) | Number of 60-second periods, out of alarm\_evaluation\_periods, that must breach for the target 5xx alarm to fire (M of N). Capped at alarm\_evaluation\_periods. | `number` | `3` | no |
| <a name="input_alarm_actions"></a> [alarm\_actions](#input\_alarm\_actions) | ARNs notified (for example SNS topics) when a CloudWatch alarm fires. When empty, no alarms are created. | `list(string)` | `[]` | no |
| <a name="input_alarm_alb_5xx_threshold"></a> [alarm\_alb\_5xx\_threshold](#input\_alarm\_alb\_5xx\_threshold) | Target 5xx responses per 60-second period above which the target 5xx alarm fires. | `number` | `10` | no |
| <a name="input_alarm_cpu_threshold"></a> [alarm\_cpu\_threshold](#input\_alarm\_cpu\_threshold) | Average service CPU utilization percentage that triggers the CPU alarm. | `number` | `80` | no |
| <a name="input_alarm_evaluation_periods"></a> [alarm\_evaluation\_periods](#input\_alarm\_evaluation\_periods) | Number of 60-second periods evaluated for each alarm. | `number` | `5` | no |
| <a name="input_alarm_memory_threshold"></a> [alarm\_memory\_threshold](#input\_alarm\_memory\_threshold) | Average service memory utilization percentage that triggers the memory alarm. | `number` | `80` | no |
| <a name="input_alb_listener_arn"></a> [alb\_listener\_arn](#input\_alb\_listener\_arn) | ARN of the existing ALB listener the listener rule attaches to. | `string` | n/a | yes |
| <a name="input_alb_security_group_id"></a> [alb\_security\_group\_id](#input\_alb\_security\_group\_id) | Security group ID of the ALB; the only source allowed to reach the tasks on container\_port. | `string` | n/a | yes |
| <a name="input_assign_public_ip"></a> [assign\_public\_ip](#input\_assign\_public\_ip) | Assign a public IP to the tasks. | `bool` | `false` | no |
| <a name="input_autoscaling_max_capacity"></a> [autoscaling\_max\_capacity](#input\_autoscaling\_max\_capacity) | Maximum task count. Set equal to autoscaling\_min\_capacity for a fixed count (CPU/memory target tracking stays enabled but cannot move it). | `number` | `1` | no |
| <a name="input_autoscaling_min_capacity"></a> [autoscaling\_min\_capacity](#input\_autoscaling\_min\_capacity) | Minimum task count. Also the initial desired count; the service ignores desired\_count changes after create (upstream), so Application Auto Scaling owns the count within min and max. | `number` | `1` | no |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | AWS region for the awslogs driver. | `string` | n/a | yes |
| <a name="input_cluster_arn"></a> [cluster\_arn](#input\_cluster\_arn) | ARN of the ECS cluster to run the service on. | `string` | n/a | yes |
| <a name="input_container_port"></a> [container\_port](#input\_container\_port) | Container port exposed to the ALB. | `number` | n/a | yes |
| <a name="input_cpu"></a> [cpu](#input\_cpu) | Task CPU units. | `number` | `256` | no |
| <a name="input_environment"></a> [environment](#input\_environment) | Container environment variables. | `map(string)` | `{}` | no |
| <a name="input_health_check_path"></a> [health\_check\_path](#input\_health\_check\_path) | Target group health check path. | `string` | `"/"` | no |
| <a name="input_host_headers"></a> [host\_headers](#input\_host\_headers) | Optional host headers the listener rule also requires. | `list(string)` | `[]` | no |
| <a name="input_image"></a> [image](#input\_image) | Container image. | `string` | n/a | yes |
| <a name="input_listener_rule_priority"></a> [listener\_rule\_priority](#input\_listener\_rule\_priority) | Listener rule priority. Must be above 50: fineract-ecs reserves 5, 15 and 50. | `number` | n/a | yes |
| <a name="input_log_retention_in_days"></a> [log\_retention\_in\_days](#input\_log\_retention\_in\_days) | CloudWatch log retention in days. | `number` | `30` | no |
| <a name="input_memory"></a> [memory](#input\_memory) | Task memory in MiB. | `number` | `512` | no |
| <a name="input_name"></a> [name](#input\_name) | Service name. Used verbatim for the service, task role, task execution role, task security group and log group (no name\_prefix). | `string` | n/a | yes |
| <a name="input_path_patterns"></a> [path\_patterns](#input\_path\_patterns) | Path patterns the listener rule matches. | `list(string)` | n/a | yes |
| <a name="input_secrets"></a> [secrets](#input\_secrets) | Secrets Manager secrets injected as container secrets, keyed by environment variable name. arn is the full secret ARN (including the random suffix); key selects a JSON key within the secret (null injects the whole secret string). The task execution role is granted secretsmanager:GetSecretValue on these ARNs; kms:Decrypt for customer-managed keys is the caller's. | <pre>map(object({<br/>    arn = string<br/>    key = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_subnet_ids"></a> [subnet\_ids](#input\_subnet\_ids) | Subnet IDs for the Fargate tasks. | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | VPC ID for the target group and task security group. | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_alarm_arns"></a> [alarm\_arns](#output\_alarm\_arns) | ARNs of every CloudWatch metric alarm created by this module (empty when alarm\_actions is empty). |
| <a name="output_log_group_name"></a> [log\_group\_name](#output\_log\_group\_name) | CloudWatch log group name. |
| <a name="output_service_arn"></a> [service\_arn](#output\_service\_arn) | ECS service ARN. |
| <a name="output_service_name"></a> [service\_name](#output\_service\_name) | ECS service name. |
| <a name="output_target_group_arn"></a> [target\_group\_arn](#output\_target\_group\_arn) | Target group ARN. |
| <a name="output_target_group_arn_suffix"></a> [target\_group\_arn\_suffix](#output\_target\_group\_arn\_suffix) | Target group ARN suffix (CloudWatch TargetGroup dimension). |
| <a name="output_task_role_arn"></a> [task\_role\_arn](#output\_task\_role\_arn) | Task role ARN. |
| <a name="output_task_role_name"></a> [task\_role\_name](#output\_task\_role\_name) | Task role name. |
| <a name="output_task_security_group_id"></a> [task\_security\_group\_id](#output\_task\_security\_group\_id) | Task security group ID. |
<!-- END_TF_DOCS -->