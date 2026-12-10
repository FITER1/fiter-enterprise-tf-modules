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
