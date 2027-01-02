<!-- BEGIN_TF_DOCS -->
# fineract-ecs

Runs Apache Fineract on an existing ECS cluster behind an ALB, with one Fargate service per enabled instance (reader, writer, batchworker, batchmanager, migration). Bring-your-own VPC, subnets, ECS cluster, database and secrets.

`name` may be at most 50 characters (the longest role is `<name>-batch_manager`, limit 64). `alb_name` (default `name`) is capped at 32 by AWS.

Listener rule priorities 5 (batch jobs), 15 (reader GET/HEAD) and 50 (writer) are reserved for `/fineract-provider` paths; other services attaching to `alb_listener_arn` must use a priority above 50.

## App metrics

With `enable_app_metrics = true` each enabled long-running service gets a non-essential ADOT collector container (64 cpu / 256 MiB, carved from the task size) that scrapes the Fineract Prometheus actuator on `localhost:<app_metrics_management_port>` and exports an allowlist of JVM, Hikari and HTTP series with the `awsemf` exporter. EMF events go through CloudWatch Logs (`logs:PutLogEvents`) to the module-created log group `/ecs/<name>/metrics`, and CloudWatch extracts the metrics into `app_metrics_namespace` (default `Fineract/<name>`) with a `service` dimension; there is no `cloudwatch:PutMetricData`. A policy limited to `logs:CreateLogStream`, `logs:PutLogEvents` and `logs:DescribeLogStreams` on that log group is attached to each module task role or, with `create_task_role = false`, to the caller's role. The actuator is served on a task-local management port (`MANAGEMENT_SERVER_PORT`, default 8081) that has no port mapping, target group or security group rule, so it is unreachable from the ALB; the main port returns 404 for `/fineract-provider/actuator/*`. An ALB path rule is not used because percent-encoded paths such as `/fineract-provider/actuator/%70rometheus` bypass it (Spring decodes the path). The module also sets `MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_INCLUDE=*` and `MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_ADDITIONAL_PATH=server:/healthz`, which serves the health group on the main port at `/fineract-provider/healthz` (`app_metrics_healthcheck_path`); the ALB target groups, the default container health check and the admin-password sidecar use that path instead of `healthcheck_path`. The image must expose the `prometheus` actuator endpoint: the caller must add `prometheus` to `FINERACT_MANAGEMENT_ENDPOINT_WEB_EXPOSURE_INCLUDE` in `env`. The scrape keeps only the allowlisted metric names to limit EMF log ingestion, and each task writes its own log stream `<service>/<task id>` (the collector's `resource_detection` processor with the `ecs` detector supplies the task id; without it `{TaskId}` resolves to `undefined`). With it off none of this is created.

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
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_admin_password_container"></a> [admin\_password\_container](#module\_admin\_password\_container) | terraform-aws-modules/ecs/aws//modules/container-definition | 6.9.0 |
| <a name="module_alb"></a> [alb](#module\_alb) | terraform-aws-modules/alb/aws | 10.5.0 |
| <a name="module_alb_sg"></a> [alb\_sg](#module\_alb\_sg) | terraform-aws-modules/security-group/aws | 5.3.1 |
| <a name="module_app_metrics_collector"></a> [app\_metrics\_collector](#module\_app\_metrics\_collector) | terraform-aws-modules/ecs/aws//modules/container-definition | 6.9.0 |
| <a name="module_ecs_container_definition"></a> [ecs\_container\_definition](#module\_ecs\_container\_definition) | terraform-aws-modules/ecs/aws//modules/container-definition | 6.9.0 |
| <a name="module_ecs_services"></a> [ecs\_services](#module\_ecs\_services) | terraform-aws-modules/ecs/aws//modules/service | 6.9.0 |
| <a name="module_task_exec_role"></a> [task\_exec\_role](#module\_task\_exec\_role) | terraform-aws-modules/iam/aws//modules/iam-role | 6.0.1 |
| <a name="module_tasks_sg"></a> [tasks\_sg](#module\_tasks\_sg) | terraform-aws-modules/security-group/aws | 5.3.1 |

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_log_group.app_metrics](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_cloudwatch_log_group.fineract](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_cloudwatch_metric_alarm.alb_5xx](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.healthy_hosts](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.service](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_cloudwatch_metric_alarm.unhealthy_hosts](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_metric_alarm) | resource |
| [aws_ecs_task_definition.migration](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ecs_task_definition) | resource |
| [aws_iam_role_policy.admin_password_secret_read](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.app_metrics_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.caller_task_role_app_metrics](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.caller_task_role_exec](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_acm_certificate_arn"></a> [acm\_certificate\_arn](#input\_acm\_certificate\_arn) | ACM certificate ARN for the HTTPS listener; used only when enable\_https is true. May be unknown at plan time. | `string` | `""` | no |
| <a name="input_admin_password_previous_secret_arn"></a> [admin\_password\_previous\_secret\_arn](#input\_admin\_password\_previous\_secret\_arn) | Optional Secrets Manager secret ARN (plain string) holding the previous `mifos` password, tried after the default when the current password does not log in. Must exist with a value; it is injected through the task definition, so a missing secret or version fails the writer task launch. Ignored unless enable\_admin\_password\_rotation is true. | `string` | `null` | no |
| <a name="input_admin_password_secret_arn"></a> [admin\_password\_secret\_arn](#input\_admin\_password\_secret\_arn) | Secrets Manager secret ARN (plain string) holding the desired password for the Fineract `mifos` admin user. Required when enable\_admin\_password\_rotation is true; the sidecar on the writer task sets that password via the Fineract API (new value, then the default `password`, then admin\_password\_previous\_secret\_arn). Ignored when the flag is false. The value must satisfy Fineract's password policy. The module grants the task execution role secretsmanager:GetSecretValue on it (add kms:Decrypt through task\_execution\_role\_policy\_arns for a customer-managed key). | `string` | `null` | no |
| <a name="input_admin_password_sidecar_image"></a> [admin\_password\_sidecar\_image](#input\_admin\_password\_sidecar\_image) | Image for the admin password sidecar; needs a POSIX shell, curl and jq. | `string` | `"badouralix/curl-jq:alpine@sha256:d51127c25948d1e3008903970d7aab91444c930f831ada62896415c3ba4f25dd"` | no |
| <a name="input_alarm_5xx_datapoints_to_alarm"></a> [alarm\_5xx\_datapoints\_to\_alarm](#input\_alarm\_5xx\_datapoints\_to\_alarm) | Number of 60-second periods, out of alarm\_evaluation\_periods, that must breach for the 5xx alarms to fire (M of N). Capped at alarm\_evaluation\_periods. | `number` | `3` | no |
| <a name="input_alarm_actions"></a> [alarm\_actions](#input\_alarm\_actions) | ARNs notified (for example SNS topics) when a CloudWatch alarm fires. When empty, no alarms are created. | `list(string)` | `[]` | no |
| <a name="input_alarm_alb_5xx_threshold"></a> [alarm\_alb\_5xx\_threshold](#input\_alarm\_alb\_5xx\_threshold) | 5xx responses per 60-second period above which each 5xx alarm fires; applied separately to the ELB-generated and the target 5xx alarms, not summed. | `number` | `10` | no |
| <a name="input_alarm_cpu_threshold"></a> [alarm\_cpu\_threshold](#input\_alarm\_cpu\_threshold) | Average service CPU utilization percentage that triggers the CPU alarms. | `number` | `80` | no |
| <a name="input_alarm_evaluation_periods"></a> [alarm\_evaluation\_periods](#input\_alarm\_evaluation\_periods) | Number of 60-second periods evaluated for each alarm. | `number` | `5` | no |
| <a name="input_alarm_memory_threshold"></a> [alarm\_memory\_threshold](#input\_alarm\_memory\_threshold) | Average service memory utilization percentage that triggers the memory alarms. | `number` | `80` | no |
| <a name="input_alb_access_logs_bucket"></a> [alb\_access\_logs\_bucket](#input\_alb\_access\_logs\_bucket) | S3 bucket name for ALB access logs. When null, access logs are disabled. The bucket policy must allow the regional ELB log delivery principal, and the bucket must use SSE-S3 (not KMS) encryption. | `string` | `null` | no |
| <a name="input_alb_access_logs_prefix"></a> [alb\_access\_logs\_prefix](#input\_alb\_access\_logs\_prefix) | Optional S3 key prefix for ALB access logs; only used when alb\_access\_logs\_bucket is set. | `string` | `null` | no |
| <a name="input_alb_deletion_protection"></a> [alb\_deletion\_protection](#input\_alb\_deletion\_protection) | Enable deletion protection on the ALB. | `bool` | `true` | no |
| <a name="input_alb_internal"></a> [alb\_internal](#input\_alb\_internal) | Whether the ALB is internal. | `bool` | `false` | no |
| <a name="input_alb_name"></a> [alb\_name](#input\_alb\_name) | ALB name (max 32 characters). Defaults to `name`. | `string` | `null` | no |
| <a name="input_alb_ssl_policy"></a> [alb\_ssl\_policy](#input\_alb\_ssl\_policy) | SSL policy for the HTTPS listener; only used when enable\_https is true. | `string` | `"ELBSecurityPolicy-TLS13-1-2-2021-06"` | no |
| <a name="input_allow_insecure_http"></a> [allow\_insecure\_http](#input\_allow\_insecure\_http) | Allow serving plain HTTP on port 80 when enable\_https is false. Development only; production must set enable\_https. | `bool` | `false` | no |
| <a name="input_app_metrics_collector_image"></a> [app\_metrics\_collector\_image](#input\_app\_metrics\_collector\_image) | ADOT collector image for the app-metrics sidecar (needs the prometheus receiver and awsemf exporter). | `string` | `"public.ecr.aws/aws-observability/aws-otel-collector:v0.52.0"` | no |
| <a name="input_app_metrics_healthcheck_path"></a> [app\_metrics\_healthcheck\_path](#input\_app\_metrics\_healthcheck\_path) | Health path served on container\_port by the additional-path health group (server:/healthz under the Fineract context path) when enable\_app\_metrics is true; change only if the image context path is not /fineract-provider; replaces healthcheck\_path for the ALB target groups, the default container health check and the admin-password sidecar. Must start with / and contain no single quote. | `string` | `"/fineract-provider/healthz"` | no |
| <a name="input_app_metrics_management_port"></a> [app\_metrics\_management\_port](#input\_app\_metrics\_management\_port) | Task-local Spring management port serving the actuator when enable\_app\_metrics is true (MANAGEMENT\_SERVER\_PORT). Not published through port mappings, target groups or security groups. | `number` | `8081` | no |
| <a name="input_app_metrics_namespace"></a> [app\_metrics\_namespace](#input\_app\_metrics\_namespace) | CloudWatch namespace for the app metrics. Null uses Fineract/<name>. | `string` | `null` | no |
| <a name="input_assign_public_ip"></a> [assign\_public\_ip](#input\_assign\_public\_ip) | Assign a public IP to tasks. Should remain false for private subnets. | `bool` | `false` | no |
| <a name="input_associate_waf"></a> [associate\_waf](#input\_associate\_waf) | Associate waf\_web\_acl\_arn with the ALB. Set to true to use waf\_web\_acl\_arn; this must be known at plan time, unlike waf\_web\_acl\_arn. | `bool` | `false` | no |
| <a name="input_aws_region"></a> [aws\_region](#input\_aws\_region) | AWS region for CloudWatch log configuration. | `string` | n/a | yes |
| <a name="input_container_healthcheck_command"></a> [container\_healthcheck\_command](#input\_container\_healthcheck\_command) | Override for the ECS container health check command. When null, busybox wget is run against container\_port and healthcheck\_path (app\_metrics\_healthcheck\_path when enable\_app\_metrics is true); set this for images without busybox/wget. | `list(string)` | `null` | no |
| <a name="input_container_port"></a> [container\_port](#input\_container\_port) | Container port exposed by the Fineract image. | `number` | `8080` | no |
| <a name="input_create_task_role"></a> [create\_task\_role](#input\_create\_task\_role) | Create a task role per service. Set to false to use task\_role\_arn instead; this must be known at plan time, unlike task\_role\_arn. | `bool` | `true` | no |
| <a name="input_database_engine"></a> [database\_engine](#input\_database\_engine) | Database engine: mysql, postgresql or mariadb. | `string` | n/a | yes |
| <a name="input_database_host"></a> [database\_host](#input\_database\_host) | Database hostname. | `string` | n/a | yes |
| <a name="input_database_port"></a> [database\_port](#input\_database\_port) | Database port. | `number` | n/a | yes |
| <a name="input_ecs_cluster_arn"></a> [ecs\_cluster\_arn](#input\_ecs\_cluster\_arn) | ECS cluster ARN for services. | `string` | n/a | yes |
| <a name="input_enable_admin_password_previous"></a> [enable\_admin\_password\_previous](#input\_enable\_admin\_password\_previous) | Inject admin\_password\_previous\_secret\_arn into the sidecar as PREVIOUS\_PASSWORD. Must be plan-time known; requires enable\_admin\_password\_rotation. | `bool` | `false` | no |
| <a name="input_enable_admin_password_rotation"></a> [enable\_admin\_password\_rotation](#input\_enable\_admin\_password\_rotation) | Run the non-essential admin password sidecar on the writer task. Must be a plan-time known value (it drives resource counts, so it cannot depend on a secret created in the same apply) and requires admin\_password\_secret\_arn, which may itself be unknown until apply. | `bool` | `false` | no |
| <a name="input_enable_app_metrics"></a> [enable\_app\_metrics](#input\_enable\_app\_metrics) | Run an ADOT collector sidecar in each long-running service that scrapes the Fineract Prometheus actuator on localhost and writes allowlisted metrics as EMF events to the module log group /ecs/<name>/metrics, and move the actuator to a task-local management port with a health additional path (healthcheck paths switch to app\_metrics\_healthcheck\_path). The caller must expose the prometheus endpoint (FINERACT\_MANAGEMENT\_ENDPOINT\_WEB\_EXPOSURE\_INCLUDE). | `bool` | `false` | no |
| <a name="input_enable_execute_command"></a> [enable\_execute\_command](#input\_enable\_execute\_command) | Enable ECS exec for services. | `bool` | `false` | no |
| <a name="input_enable_https"></a> [enable\_https](#input\_enable\_https) | Serve HTTPS on 443 with HTTP 80 redirecting to it. Requires acm\_certificate\_arn. When false, allow\_insecure\_http must be true. Explicit so the listener layout is known at plan even when the certificate is created in the same apply. | `bool` | `false` | no |
| <a name="input_env"></a> [env](#input\_env) | Environment variables applied to every Fineract service and the migration task. | `map(any)` | n/a | yes |
| <a name="input_fineract_default_tenant"></a> [fineract\_default\_tenant](#input\_fineract\_default\_tenant) | Identifier of the default Fineract tenant. | `string` | n/a | yes |
| <a name="input_fineract_default_tenant_db"></a> [fineract\_default\_tenant\_db](#input\_fineract\_default\_tenant\_db) | Name of the default Fineract tenant database (FINERACT\_DEFAULT\_TENANTDB\_NAME); separate from the tenant store fineract\_tenant\_db. | `string` | `"fineract_default"` | no |
| <a name="input_fineract_tenant_db"></a> [fineract\_tenant\_db](#input\_fineract\_tenant\_db) | Name of the Fineract tenant store database. | `string` | n/a | yes |
| <a name="input_health_check_grace_period_seconds"></a> [health\_check\_grace\_period\_seconds](#input\_health\_check\_grace\_period\_seconds) | Seconds ECS ignores load balancer health checks after a task starts; Fineract boot takes about 4-5 minutes. | `number` | `600` | no |
| <a name="input_healthcheck_path"></a> [healthcheck\_path](#input\_healthcheck\_path) | HTTP path used by the ALB target group health checks and the default container health check; with enable\_app\_metrics, app\_metrics\_healthcheck\_path is used instead. Must start with / and contain no single quote. | `string` | n/a | yes |
| <a name="input_image"></a> [image](#input\_image) | Container image URI for Fineract. | `string` | n/a | yes |
| <a name="input_instances"></a> [instances](#input\_instances) | Per-instance settings (reader, writer, batchworker, batchmanager, migration): enablement, replicas, CPU/memory, autoscaling and extra env. | <pre>object({<br/>    reader = object({<br/>      enabled                           = bool<br/>      replicas                          = number<br/>      memory                            = optional(number, 4096)<br/>      cpu                               = optional(number, 2048)<br/>      autoscaling_enabled               = bool<br/>      minReplicas                       = number<br/>      maxReplicas                       = number<br/>      targetCPUUtilizationPercentage    = number<br/>      targetMemoryUtilizationPercentage = number<br/>      env                               = map(any)<br/>    })<br/>    writer = object({<br/>      enabled                           = bool<br/>      replicas                          = number<br/>      memory                            = optional(number, 4096)<br/>      cpu                               = number<br/>      autoscaling_enabled               = bool<br/>      minReplicas                       = number<br/>      maxReplicas                       = number<br/>      targetCPUUtilizationPercentage    = number<br/>      targetMemoryUtilizationPercentage = number<br/>      env                               = map(any)<br/>    })<br/>    batchworker = object({<br/>      enabled                           = bool<br/>      replicas                          = number<br/>      memory                            = optional(number, 2048)<br/>      cpu                               = number<br/>      autoscaling_enabled               = bool<br/>      minReplicas                       = number<br/>      maxReplicas                       = number<br/>      targetCPUUtilizationPercentage    = number<br/>      targetMemoryUtilizationPercentage = number<br/>      env                               = map(any)<br/>    })<br/>    batchmanager = object({<br/>      enabled                           = bool<br/>      replicas                          = number<br/>      memory                            = optional(number, 4096)<br/>      cpu                               = number<br/>      autoscaling_enabled               = bool<br/>      minReplicas                       = number<br/>      maxReplicas                       = number<br/>      targetCPUUtilizationPercentage    = number<br/>      targetMemoryUtilizationPercentage = number<br/>      env                               = map(any)<br/>    })<br/>    migration = object({<br/>      enabled = bool<br/>      memory  = optional(number, 2048)<br/>      cpu     = number<br/>      env     = map(any)<br/>    })<br/>  })</pre> | n/a | yes |
| <a name="input_log_kms_key_arn"></a> [log\_kms\_key\_arn](#input\_log\_kms\_key\_arn) | Optional KMS key ARN used to encrypt the CloudWatch log group. The key policy must allow the logs service. | `string` | `null` | no |
| <a name="input_log_retention_in_days"></a> [log\_retention\_in\_days](#input\_log\_retention\_in\_days) | CloudWatch log retention in days. | `number` | `90` | no |
| <a name="input_name"></a> [name](#input\_name) | Base name for all resources (max 50 characters). | `string` | n/a | yes |
| <a name="input_private_subnet_ids"></a> [private\_subnet\_ids](#input\_private\_subnet\_ids) | Private subnet IDs for ECS tasks. | `list(string)` | n/a | yes |
| <a name="input_public_subnet_ids"></a> [public\_subnet\_ids](#input\_public\_subnet\_ids) | Public subnet IDs for the ALB. | `list(string)` | n/a | yes |
| <a name="input_secrets"></a> [secrets](#input\_secrets) | Secrets Manager secrets injected as container secrets, keyed by environment variable name. arn is the full secret ARN (including the random suffix); key selects a JSON key within the secret (null injects the whole secret string). Rendered as <arn>:<key>:: . The caller must grant the task execution role secretsmanager:GetSecretValue on these ARNs (and kms:Decrypt for customer-managed KMS keys), e.g. via task\_execution\_role\_policy\_arns; the module does not. | <pre>map(object({<br/>    arn = string<br/>    key = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Additional tags applied to all resources. | `map(string)` | `{}` | no |
| <a name="input_task_execution_role_policy_arns"></a> [task\_execution\_role\_policy\_arns](#input\_task\_execution\_role\_policy\_arns) | Additional managed policy ARNs to attach to the ECS task execution role. The caller must grant this role secretsmanager:GetSecretValue on the ARNs in var.secrets (and kms:Decrypt for customer-managed KMS keys); the module does not. | `map(string)` | `{}` | no |
| <a name="input_task_role_arn"></a> [task\_role\_arn](#input\_task\_role\_arn) | IAM role ARN used as the task role by the services and the migration task when create\_task\_role is false; must be empty otherwise. When create\_task\_role is true each service gets a module-created task role and the migration task has none. | `string` | `""` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | VPC ID where resources are created. | `string` | n/a | yes |
| <a name="input_waf_web_acl_arn"></a> [waf\_web\_acl\_arn](#input\_waf\_web\_acl\_arn) | WAFv2 web ACL ARN to associate with the ALB when associate\_waf is true; must be null otherwise. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_alarm_arns"></a> [alarm\_arns](#output\_alarm\_arns) | ARNs of every CloudWatch metric alarm created by this module (empty when alarm\_actions is empty). |
| <a name="output_alb_arn_suffix"></a> [alb\_arn\_suffix](#output\_alb\_arn\_suffix) | ARN suffix of the Application Load Balancer (CloudWatch LoadBalancer dimension). |
| <a name="output_alb_dns_name"></a> [alb\_dns\_name](#output\_alb\_dns\_name) | DNS name of the Application Load Balancer. |
| <a name="output_alb_listener_arn"></a> [alb\_listener\_arn](#output\_alb\_listener\_arn) | ARN of the primary ALB listener. |
| <a name="output_alb_listener_port"></a> [alb\_listener\_port](#output\_alb\_listener\_port) | Port of the primary ALB listener. |
| <a name="output_alb_security_group_id"></a> [alb\_security\_group\_id](#output\_alb\_security\_group\_id) | Security group ID for the ALB. |
| <a name="output_container_port"></a> [container\_port](#output\_container\_port) | Container port used by the services. |
| <a name="output_ecs_cluster_arn"></a> [ecs\_cluster\_arn](#output\_ecs\_cluster\_arn) | ECS cluster ARN. |
| <a name="output_ecs_service_arns"></a> [ecs\_service\_arns](#output\_ecs\_service\_arns) | ECS service ARNs keyed by service name. |
| <a name="output_migration_run_command"></a> [migration\_run\_command](#output\_migration\_run\_command) | AWS CLI command to run the one-off migration task (null when migration is disabled). |
| <a name="output_migration_task_definition_arn"></a> [migration\_task\_definition\_arn](#output\_migration\_task\_definition\_arn) | ARN of the one-off migration task definition (null when migration is disabled). |
| <a name="output_private_subnet_ids"></a> [private\_subnet\_ids](#output\_private\_subnet\_ids) | Private subnet IDs used by ECS tasks. |
| <a name="output_public_subnet_ids"></a> [public\_subnet\_ids](#output\_public\_subnet\_ids) | Public subnet IDs used by the ALB. |
| <a name="output_service_desired_counts"></a> [service\_desired\_counts](#output\_service\_desired\_counts) | Desired counts for ECS services keyed by service name. |
| <a name="output_service_target_group_arn_suffixes"></a> [service\_target\_group\_arn\_suffixes](#output\_service\_target\_group\_arn\_suffixes) | Target group ARN suffix per ECS service, keyed like ecs\_service\_arns (null for services without a target group, such as batch\_worker when batch\_manager is enabled). |
| <a name="output_target_group_arn_suffixes"></a> [target\_group\_arn\_suffixes](#output\_target\_group\_arn\_suffixes) | Target group ARN suffixes (CloudWatch TargetGroup dimension) keyed by service type (reader and batch only when enabled). |
| <a name="output_target_group_arns"></a> [target\_group\_arns](#output\_target\_group\_arns) | Target group ARNs keyed by service type (reader and batch only when enabled). |
| <a name="output_tasks_security_group_id"></a> [tasks\_security\_group\_id](#output\_tasks\_security\_group\_id) | Security group ID for ECS tasks. |
| <a name="output_vpc_id"></a> [vpc\_id](#output\_vpc\_id) | VPC ID in use. |
<!-- END_TF_DOCS -->