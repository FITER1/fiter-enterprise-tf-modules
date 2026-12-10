<!-- DO NOT UPDATE: Document auto-generated! -->
# AWS RDS Aurora Cluster Module

Provisioned Aurora (aurora-postgresql or aurora-mysql, engine-derived defaults) cluster on `terraform-aws-modules/rds-aurora/aws`.
One writer instance (key `writer`) plus an optional reader (key `reader`) toggled by `reader_enabled`.
Aurora Standard storage, managed master password in Secrets Manager, dedicated security group.

The cluster security group has no egress rules. Features needing outbound access (`aws_lambda`, `aws_s3` import/export) require egress rules to be added.

## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.1 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.61 |
| <a name="requirement_random"></a> [random](#requirement\_random) | >= 3.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | 6.38.0 |
| <a name="provider_random"></a> [random](#provider\_random) | >= 3.0 |

## Usage
To use this module in your Terraform environment, include it in your Terraform configuration with the necessary parameters. Below is an example of how to use this module:

```hcl
# Aurora cluster: one writer, optional reader. Plan mysql with -var engine=aurora-mysql.

variable "engine" {
  type    = string
  default = "aurora-postgresql"
}

variable "enable_scheduler" {
  type    = bool
  default = false
}

# --- Dependencies ---

module "vpc" {
  source      = "./../../vpc"
  environment = "dev"
  customer    = "example-customer"
  vpc_cidr    = "10.0.0.0/16"
  common_tags = { Name = "example-customer-dev", Environment = "dev" }
}

# --- RDS Cluster ---

module "rds_cluster" {
  source = "../"

  db_identifier   = "example-customer-dev-db" # alphanumeric and hyphens only
  initial_db_name = "appdb"

  # Engine
  engine = var.engine # version, family, port, log exports and username default per engine

  # Sizing
  instance_class        = "db.t4g.medium"
  reader_enabled        = false # true adds a reader instance; writer and cluster are unchanged
  reader_instance_class = null  # defaults to instance_class

  # Networking
  vpc_id                    = module.vpc.vpc_id
  subnets                   = module.vpc.private_subnets
  allowed_cidr_blocks       = ["10.0.0.0/16"]
  allow_self_ingress        = true
  disable_rds_public_access = true

  # Observability
  performance_insights_enabled          = true
  performance_insights_retention_period = 7
  monitoring_interval                   = 60
  create_monitoring_role                = true

  # Scheduler: stop 19:00 / start 07:00 Mon-Fri; Aurora auto-starts a stopped cluster after 7 days
  enable_scheduler   = var.enable_scheduler
  scheduler_timezone = "Europe/London"
  cron_schedules = [
    {
      name                = "stop"
      schedule_expression = "cron(0 19 ? * MON-FRI *)"
      action              = "stop"
      description         = "Stop cluster at 19:00 Mon-Fri"
    },
    {
      name                = "start"
      schedule_expression = "cron(0 7 ? * MON-FRI *)"
      action              = "start"
      description         = "Start cluster at 07:00 Mon-Fri"
    },
  ]

  skip_final_snapshot      = true # set to false in production to retain a final snapshot on destroy
  rds_db_delete_protection = false

  tags = {
    Name        = "example-customer-dev-db"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}
```

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_aurora"></a> [aurora](#module\_aurora) | terraform-aws-modules/rds-aurora/aws | ~> 10.0 |
| <a name="module_eventbridge_scheduler_role"></a> [eventbridge\_scheduler\_role](#module\_eventbridge\_scheduler\_role) | ../generic_iam_role | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_scheduler_schedule.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/scheduler_schedule) | resource |
| [aws_vpc_security_group_ingress_rule.self](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [random_id.final_snapshot](https://registry.terraform.io/providers/hashicorp/random/latest/docs/resources/id) | resource |
| [aws_iam_policy_document.scheduler](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_allow_major_version_upgrade"></a> [allow\_major\_version\_upgrade](#input\_allow\_major\_version\_upgrade) | Allow major engine version upgrades | `bool` | `false` | no |
| <a name="input_allow_self_ingress"></a> [allow\_self\_ingress](#input\_allow\_self\_ingress) | Allow the cluster security group to reach itself on the cluster port | `bool` | `false` | no |
| <a name="input_allowed_cidr_blocks"></a> [allowed\_cidr\_blocks](#input\_allowed\_cidr\_blocks) | IPv4 CIDRs allowed to connect on the cluster port (e.g. the VPC CIDR). Order-sensitive: append new CIDRs | `list(string)` | `[]` | no |
| <a name="input_allowed_security_group_ids"></a> [allowed\_security\_group\_ids](#input\_allowed\_security\_group\_ids) | Security group IDs allowed to connect on the cluster port. Order-sensitive: append new IDs | `list(string)` | `[]` | no |
| <a name="input_apply_immediately"></a> [apply\_immediately](#input\_apply\_immediately) | Apply modifications immediately instead of in the next maintenance window | `bool` | `false` | no |
| <a name="input_auto_minor_version_upgrade"></a> [auto\_minor\_version\_upgrade](#input\_auto\_minor\_version\_upgrade) | Apply minor engine upgrades automatically on instances | `bool` | `true` | no |
| <a name="input_backtrack_window"></a> [backtrack\_window](#input\_backtrack\_window) | Backtrack window in seconds (0-259200). aurora-mysql only; creation/restore only, cannot be enabled on an existing cluster. Null or 0 disables | `number` | `null` | no |
| <a name="input_backup_retention_period"></a> [backup\_retention\_period](#input\_backup\_retention\_period) | Number of Days to store Automated backup | `number` | `15` | no |
| <a name="input_backup_window"></a> [backup\_window](#input\_backup\_window) | Daily time range for automated backups | `string` | `"03:00-06:00"` | no |
| <a name="input_ca_cert_identifier"></a> [ca\_cert\_identifier](#input\_ca\_cert\_identifier) | CA certificate identifier, applied per instance (cluster-level is Multi-AZ DB cluster only) | `string` | `"rds-ca-rsa2048-g1"` | no |
| <a name="input_cloudwatch_log_group_retention_in_days"></a> [cloudwatch\_log\_group\_retention\_in\_days](#input\_cloudwatch\_log\_group\_retention\_in\_days) | Retention in days of the exported log groups | `number` | `30` | no |
| <a name="input_cluster_parameters"></a> [cluster\_parameters](#input\_cluster\_parameters) | Extra cluster parameter group parameters | <pre>list(object({<br/>    name         = string<br/>    value        = string<br/>    apply_method = optional(string, "immediate")<br/>  }))</pre> | `[]` | no |
| <a name="input_copy_tags_to_snapshot"></a> [copy\_tags\_to\_snapshot](#input\_copy\_tags\_to\_snapshot) | Copy cluster tags to snapshots | `bool` | `true` | no |
| <a name="input_create_cloudwatch_log_group"></a> [create\_cloudwatch\_log\_group](#input\_create\_cloudwatch\_log\_group) | Manage the CloudWatch log groups for exported logs | `bool` | `true` | no |
| <a name="input_create_monitoring_role"></a> [create\_monitoring\_role](#input\_create\_monitoring\_role) | Create the enhanced monitoring IAM role (only when monitoring\_interval > 0) | `bool` | `false` | no |
| <a name="input_cron_schedules"></a> [cron\_schedules](#input\_cron\_schedules) | Cluster stop/start schedules. Aurora restarts a stopped cluster automatically after 7 days, and a stop fails while a writer or reader is not in the available state | <pre>list(object({<br/>    name                = string<br/>    schedule_expression = string<br/>    action              = string<br/>    description         = string<br/>  }))</pre> | `[]` | no |
| <a name="input_database_insights_mode"></a> [database\_insights\_mode](#input\_database\_insights\_mode) | Database Insights mode: standard or advanced. null = standard. advanced forces cluster and instance Performance Insights on with 465-day retention | `string` | `null` | no |
| <a name="input_db_identifier"></a> [db\_identifier](#input\_db\_identifier) | Name of Database Identifier | `string` | n/a | yes |
| <a name="input_disable_rds_public_access"></a> [disable\_rds\_public\_access](#input\_disable\_rds\_public\_access) | Turn Off Public RDS Access | `bool` | `false` | no |
| <a name="input_enable_scheduler"></a> [enable\_scheduler](#input\_enable\_scheduler) | Create the EventBridge Scheduler IAM role and stop/start schedules. Requires at least one entry in `cron_schedules`. The role name is `RDSSchedulerRole<Title(db_identifier)>-role`, so `db_identifier` must be 43 characters or fewer | `bool` | `false` | no |
| <a name="input_enabled_cloudwatch_logs_exports"></a> [enabled\_cloudwatch\_logs\_exports](#input\_enabled\_cloudwatch\_logs\_exports) | Log types exported to CloudWatch. Null = engine default (postgresql; audit, error, general, slowquery) | `list(string)` | `null` | no |
| <a name="input_encrypt_db_storage"></a> [encrypt\_db\_storage](#input\_encrypt\_db\_storage) | Enable Storage Encryption | `bool` | `true` | no |
| <a name="input_engine"></a> [engine](#input\_engine) | The database engine to use: aurora-postgresql or aurora-mysql | `string` | `"aurora-postgresql"` | no |
| <a name="input_engine_version"></a> [engine\_version](#input\_engine\_version) | Engine version. Null = engine default (aurora-postgresql 16.13, aurora-mysql 8.4.mysql\_aurora.8.4.12) | `string` | `null` | no |
| <a name="input_final_snapshot_identifier_prefix"></a> [final\_snapshot\_identifier\_prefix](#input\_final\_snapshot\_identifier\_prefix) | Final snapshot identifier is `<prefix>-<db_identifier>-<random hex>` when skip\_final\_snapshot is false | `string` | `"final"` | no |
| <a name="input_initial_db_name"></a> [initial\_db\_name](#input\_initial\_db\_name) | Name of the db created initially | `string` | `null` | no |
| <a name="input_instance_class"></a> [instance\_class](#input\_instance\_class) | Instance class of the writer instance eg. db.t4g.medium | `string` | n/a | yes |
| <a name="input_kms_key_id"></a> [kms\_key\_id](#input\_kms\_key\_id) | KMS key ARN for storage encryption. Defaults to the aws/rds key | `string` | `null` | no |
| <a name="input_maintenance_window"></a> [maintenance\_window](#input\_maintenance\_window) | Weekly time range for maintenance | `string` | `"Mon:00:00-Mon:03:00"` | no |
| <a name="input_manage_master_user_password"></a> [manage\_master\_user\_password](#input\_manage\_master\_user\_password) | Let RDS manage the master user password in Secrets Manager | `bool` | `true` | no |
| <a name="input_monitoring_interval"></a> [monitoring\_interval](#input\_monitoring\_interval) | Enhanced Monitoring interval in seconds (0 disables) | `number` | `0` | no |
| <a name="input_performance_insights_enabled"></a> [performance\_insights\_enabled](#input\_performance\_insights\_enabled) | Enable Performance Insights | `bool` | `false` | no |
| <a name="input_performance_insights_kms_key_id"></a> [performance\_insights\_kms\_key\_id](#input\_performance\_insights\_kms\_key\_id) | KMS key ARN for Performance Insights. Defaults to the aws/rds key | `string` | `null` | no |
| <a name="input_performance_insights_retention_period"></a> [performance\_insights\_retention\_period](#input\_performance\_insights\_retention\_period) | Performance Insights retention days (used when enabled) | `number` | `7` | no |
| <a name="input_port"></a> [port](#input\_port) | Port for the database. Null = engine default (5432, 3306) | `number` | `null` | no |
| <a name="input_rds_db_delete_protection"></a> [rds\_db\_delete\_protection](#input\_rds\_db\_delete\_protection) | Whether the cluster should have delete protection enabled | `bool` | `true` | no |
| <a name="input_rds_family"></a> [rds\_family](#input\_rds\_family) | Cluster parameter group family. Null = engine default (aurora-postgresql16, aurora-mysql8.4) | `string` | `null` | no |
| <a name="input_reader_enabled"></a> [reader\_enabled](#input\_reader\_enabled) | Create a reader instance (key `reader`, promotion tier 1) | `bool` | `false` | no |
| <a name="input_reader_instance_class"></a> [reader\_instance\_class](#input\_reader\_instance\_class) | Instance class of the reader. Defaults to `instance_class` | `string` | `null` | no |
| <a name="input_restore_to_point_in_time"></a> [restore\_to\_point\_in\_time](#input\_restore\_to\_point\_in\_time) | Clone or point-in-time restore of an existing Aurora cluster | <pre>object({<br/>    restore_to_time            = optional(string)<br/>    restore_type               = optional(string)<br/>    source_cluster_identifier  = optional(string)<br/>    source_cluster_resource_id = optional(string)<br/>    use_latest_restorable_time = optional(bool)<br/>  })</pre> | `null` | no |
| <a name="input_scheduler_timezone"></a> [scheduler\_timezone](#input\_scheduler\_timezone) | Timezone for the schedules | `string` | `"Europe/London"` | no |
| <a name="input_security_group_name"></a> [security\_group\_name](#input\_security\_group\_name) | Override the security group name. Defaults to `<db_identifier>-rds-sg` | `string` | `null` | no |
| <a name="input_skip_final_snapshot"></a> [skip\_final\_snapshot](#input\_skip\_final\_snapshot) | Skip the final DB snapshot on destroy | `bool` | `true` | no |
| <a name="input_snapshot_identifier"></a> [snapshot\_identifier](#input\_snapshot\_identifier) | Cluster snapshot to restore from. Master username and DB name come from the snapshot (username/initial\_db\_name are not sent on restore); engine\_version must be >= the snapshot's. Changes after creation are ignored | `string` | `null` | no |
| <a name="input_storage_type"></a> [storage\_type](#input\_storage\_type) | Cluster storage type. "" or "aurora" = Aurora Standard, "aurora-iopt1" = I/O-Optimized | `string` | `""` | no |
| <a name="input_subnets"></a> [subnets](#input\_subnets) | List of subnets to use for the DB subnet group | `list(string)` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags to be applied to the resources | `map(string)` | `{}` | no |
| <a name="input_username"></a> [username](#input\_username) | Username for the root account of db. Null = engine default (postgres, admin) | `string` | `null` | no |
| <a name="input_vpc_id"></a> [vpc\_id](#input\_vpc\_id) | Vpc to deploy the Cluster | `string` | n/a | yes |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_admin_secret_arn"></a> [admin\_secret\_arn](#output\_admin\_secret\_arn) | ARN of the managed master user secret in AWS Secrets Manager |
| <a name="output_cluster_endpoint"></a> [cluster\_endpoint](#output\_cluster\_endpoint) | Writer endpoint of the cluster |
| <a name="output_cluster_identifier"></a> [cluster\_identifier](#output\_cluster\_identifier) | Cluster identifier |
| <a name="output_cluster_port"></a> [cluster\_port](#output\_cluster\_port) | Cluster port |
| <a name="output_cluster_reader_endpoint"></a> [cluster\_reader\_endpoint](#output\_cluster\_reader\_endpoint) | Reader endpoint of the cluster (resolves to the writer when no reader exists) |
| <a name="output_security_group_id"></a> [security\_group\_id](#output\_security\_group\_id) | Security group ID of the cluster |
| <a name="output_writer_instance_identifier"></a> [writer\_instance\_identifier](#output\_writer\_instance\_identifier) | Identifier of the instance keyed `writer` (may be the reader after a failover) |
<!-- End of Document -->