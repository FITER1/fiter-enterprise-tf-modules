/**
 * # fineract-ecs
 *
 * Runs Apache Fineract on an existing ECS cluster behind an ALB, with one Fargate service per enabled instance (reader, writer, batchworker, batchmanager, migration). Bring-your-own VPC, subnets, ECS cluster, database and secrets.
 *
 * `name` may be at most 50 characters (the longest role is `<name>-batch_manager`, limit 64). `alb_name` (default `name`) is capped at 32 by AWS.
 *
 * Listener rule priorities 5 (batch jobs), 15 (reader GET/HEAD) and 50 (writer) are reserved for `/fineract-provider` paths; other services attaching to `alb_listener_arn` must use a priority above 50.
 *
 * ## App metrics
 *
 * With `enable_app_metrics = true` each enabled long-running service gets a non-essential ADOT collector container (64 cpu / 256 MiB, carved from the task size) that scrapes the Fineract Prometheus actuator on `localhost:<app_metrics_management_port>` and exports an allowlist of JVM, Hikari and HTTP series with the `awsemf` exporter. EMF events go through CloudWatch Logs (`logs:PutLogEvents`) to the module-created log group `/ecs/<name>/metrics`, and CloudWatch extracts the metrics into `app_metrics_namespace` (default `Fineract/<name>`) with a `service` dimension; there is no `cloudwatch:PutMetricData`. A policy limited to `logs:CreateLogStream`, `logs:PutLogEvents` and `logs:DescribeLogStreams` on that log group is attached to each module task role or, with `create_task_role = false`, to the caller's role. The actuator is served on a task-local management port (`MANAGEMENT_SERVER_PORT`, default 8081) that has no port mapping, target group or security group rule, so it is unreachable from the ALB; the main port returns 404 for `/fineract-provider/actuator/*`. An ALB path rule is not used because percent-encoded paths such as `/fineract-provider/actuator/%70rometheus` bypass it (Spring decodes the path). The module also sets `MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_INCLUDE=*` and `MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_ADDITIONAL_PATH=server:/healthz`, which serves the health group on the main port at `/fineract-provider/healthz` (`app_metrics_healthcheck_path`); the ALB target groups, the default container health check and the admin-password sidecar use that path instead of `healthcheck_path`. The image must expose the `prometheus` actuator endpoint: the caller must add `prometheus` to `FINERACT_MANAGEMENT_ENDPOINT_WEB_EXPOSURE_INCLUDE` in `env`. The scrape keeps only the allowlisted metric names to limit EMF log ingestion, and each task writes its own log stream `<service>/<task id>` (the collector's `resource_detection` processor with the `ecs` detector supplies the task id; without it `{TaskId}` resolves to `undefined`). With it off none of this is created.
 */

module "alb_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.1"

  name        = "${var.name}-alb"
  description = "ALB security group for Fineract"
  vpc_id      = var.vpc_id

  ingress_rules       = local.alb_ingress_rules
  ingress_cidr_blocks = ["0.0.0.0/0"]

  egress_rules = ["all-all"]

  tags = local.tags
}

module "tasks_sg" {
  source  = "terraform-aws-modules/security-group/aws"
  version = "5.3.1"

  name        = "${var.name}-tasks"
  description = "Task security group for Fineract"
  vpc_id      = var.vpc_id

  ingress_with_source_security_group_id = [
    {
      from_port                = var.container_port
      to_port                  = var.container_port
      protocol                 = "tcp"
      source_security_group_id = module.alb_sg.security_group_id
      description              = "Allow ALB traffic"
    }
  ]

  ingress_with_self = [
    {
      from_port   = var.container_port
      to_port     = var.container_port
      protocol    = "tcp"
      description = "Allow inter-service traffic"
    }
  ]

  egress_rules = ["all-all"]

  tags = local.tags
}

module "alb" {
  source  = "terraform-aws-modules/alb/aws"
  version = "10.5.0"

  name               = coalesce(var.alb_name, var.name)
  load_balancer_type = "application"
  vpc_id             = var.vpc_id
  subnets            = var.public_subnet_ids

  create_security_group = false
  security_groups       = [module.alb_sg.security_group_id]
  internal              = var.alb_internal

  enable_deletion_protection = var.alb_deletion_protection

  access_logs = var.alb_access_logs_bucket != null ? {
    bucket = var.alb_access_logs_bucket
    prefix = var.alb_access_logs_prefix
  } : null

  associate_web_acl = var.associate_waf
  web_acl_arn       = var.waf_web_acl_arn

  target_groups = merge(
    {
      writer = {
        name_prefix       = "wr"
        backend_protocol  = "HTTP"
        backend_port      = var.container_port
        target_type       = "ip"
        create_attachment = false
        health_check = {
          enabled             = true
          path                = local.effective_healthcheck_path
          matcher             = "200-399"
          interval            = 60
          timeout             = 5
          healthy_threshold   = 2
          unhealthy_threshold = 5
        }
      }
    },
    local.reader_enabled ? {
      reader = {
        name_prefix       = "rd"
        backend_protocol  = "HTTP"
        backend_port      = var.container_port
        target_type       = "ip"
        create_attachment = false
        health_check = {
          enabled             = true
          path                = local.effective_healthcheck_path
          matcher             = "200-399"
          interval            = 60
          timeout             = 5
          healthy_threshold   = 2
          unhealthy_threshold = 2
        }
      }
    } : {},
    local.job_enabled ? {
      batch = {
        name_prefix       = "bt"
        backend_protocol  = "HTTP"
        backend_port      = var.container_port
        target_type       = "ip"
        create_attachment = false
        health_check = {
          enabled             = true
          path                = local.effective_healthcheck_path
          matcher             = "200-399"
          interval            = 60
          timeout             = 5
          healthy_threshold   = 2
          unhealthy_threshold = 2
        }
      }
    } : {}
  )

  listeners = merge(local.http_redirect_listener, {
    main = merge(
      {
        port     = local.listener_port
        protocol = local.listener_protocol
      },
      var.enable_https ? {
        certificate_arn = var.acm_certificate_arn
        ssl_policy      = var.alb_ssl_policy
      } : {},
      {
        forward = {
          target_group_key = "writer"
        }
        rules = merge(
          {},
          local.reader_enabled ? {
            reader_get = {
              priority = local.listener_rule_priority.reader_get
              actions = [
                {
                  forward = {
                    target_group_key = "reader"
                  }
                }
              ]
              conditions = [
                {
                  http_request_method = {
                    values = ["GET", "HEAD"]
                  }
                },
                {
                  path_pattern = {
                    values = local.fineract_path_patterns
                  }
                }
              ]
            }
          } : {},
          {
            writer = {
              priority = local.listener_rule_priority.writer
              actions = [
                {
                  forward = {
                    target_group_key = "writer"
                  }
                }
              ]
              conditions = [
                {
                  path_pattern = {
                    values = local.fineract_path_patterns
                  }
                }
              ]
            }
          },
          local.job_enabled ? {
            batch_jobs = {
              priority = local.listener_rule_priority.batch_jobs
              actions = [
                {
                  forward = {
                    target_group_key = "batch"
                  }
                }
              ]
              conditions = [
                {
                  path_pattern = {
                    values = ["/fineract-provider/api/v1/jobs*"]
                  }
                }
              ]
            }
          } : {}
        )
      }
    )
  })

  tags = local.tags
}

resource "aws_cloudwatch_log_group" "fineract" {
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_in_days
  kms_key_id        = var.log_kms_key_arn
  tags              = local.tags
}

resource "aws_cloudwatch_log_group" "app_metrics" {
  count = var.enable_app_metrics ? 1 : 0

  name              = local.app_metrics_log_group_name
  retention_in_days = var.log_retention_in_days
  kms_key_id        = var.log_kms_key_arn
  tags              = local.tags
}

module "task_exec_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.0.1"

  name            = "${var.name}-ecs-task-exec"
  use_name_prefix = false

  trust_policy_permissions = {
    ECSAssumeRole = {
      actions = ["sts:AssumeRole"]
      principals = [
        {
          type        = "Service"
          identifiers = ["ecs-tasks.amazonaws.com"]
        }
      ]
    }
  }

  policies = merge(
    {
      AmazonECSTaskExecutionRolePolicy = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
    },
    var.task_execution_role_policy_arns
  )

  tags = local.tags
}

module "ecs_services" {
  source  = "terraform-aws-modules/ecs/aws//modules/service"
  version = "6.9.0"

  for_each = { for service, config in local.services : service => config if config.enabled && service != "migration" }

  name        = "${var.name}-${each.key}"
  cluster_arn = var.ecs_cluster_arn

  launch_type   = "FARGATE"
  cpu           = each.value.cpu
  memory        = each.value.memory
  desired_count = each.value.desired_count

  subnet_ids         = var.private_subnet_ids
  security_group_ids = [module.tasks_sg.security_group_id]
  assign_public_ip   = var.assign_public_ip

  # All services (and the migration task) share one execution role.
  create_task_exec_iam_role = false
  task_exec_iam_role_arn    = module.task_exec_role.arn

  enable_execute_command = var.enable_execute_command

  create_tasks_iam_role          = var.create_task_role
  tasks_iam_role_arn             = var.create_task_role ? null : var.task_role_arn
  tasks_iam_role_use_name_prefix = false

  health_check_grace_period_seconds = local.health_check_grace_period_seconds[each.key]

  load_balancer = each.value.attach_lb ? {
    default = {
      target_group_arn = module.alb.target_groups[each.value.target_group].arn
      container_name   = local.container_name
      container_port   = var.container_port
    }
  } : {}

  enable_autoscaling       = each.value.autoscaling_enabled
  autoscaling_min_capacity = each.value.autoscaling_min
  autoscaling_max_capacity = each.value.autoscaling_max
  autoscaling_policies = each.value.autoscaling_enabled ? {
    cpu = {
      policy_type = "TargetTrackingScaling"
      target_tracking_scaling_policy_configuration = {
        predefined_metric_specification = {
          predefined_metric_type = "ECSServiceAverageCPUUtilization"
        }
        target_value       = each.value.autoscaling_cpu
        scale_in_cooldown  = 300
        scale_out_cooldown = 300
      }
    }
    memory = {
      policy_type = "TargetTrackingScaling"
      target_tracking_scaling_policy_configuration = {
        predefined_metric_specification = {
          predefined_metric_type = "ECSServiceAverageMemoryUtilization"
        }
        target_value       = each.value.autoscaling_memory
        scale_in_cooldown  = 300
        scale_out_cooldown = 300
      }
    }
  } : {}

  container_definitions = merge(
    {
      "${each.key}" = merge(module.ecs_container_definition[each.key].container_definition, {
        create_cloudwatch_log_group = false # the service submodule would otherwise create /aws/ecs/<name>/fineract
      })
    },
    each.key == "writer" && local.admin_password_enabled ? {
      admin-password = merge(module.admin_password_container[0].container_definition, {
        create_cloudwatch_log_group = false
      })
    } : {},
    var.enable_app_metrics ? {
      otel-collector = merge(module.app_metrics_collector[each.key].container_definition, {
        create_cloudwatch_log_group = false
      })
    } : {}
  )

  tags = local.tags
}

module "ecs_container_definition" {
  source  = "terraform-aws-modules/ecs/aws//modules/container-definition"
  version = "6.9.0"

  for_each = { for service, config in local.services : service => config if config.enabled }

  name  = "fineract"
  image = var.image

  # Logs go to aws_cloudwatch_log_group.fineract; the submodule would otherwise
  # create a /aws/ecs/fineract group per instance.
  create_cloudwatch_log_group = false

  portMappings = [
    {
      name          = "http"
      containerPort = var.container_port
      hostPort      = var.container_port
      protocol      = "tcp"
    }
  ]

  environment = [
    for key, value in merge(each.value.env, each.key != "migration" ? local.app_metrics_env : {}) : {
      name  = key
      value = value
    }
  ]

  secrets = [
    for name, secret in var.secrets : {
      name      = name
      valueFrom = secret.key != null ? "${secret.arn}:${secret.key}::" : secret.arn
    }
  ]
  readonlyRootFilesystem = false
  logConfiguration = {
    logDriver = "awslogs"
    options = {
      awslogs-group         = aws_cloudwatch_log_group.fineract.name
      awslogs-region        = var.aws_region
      awslogs-stream-prefix = each.key
    }
  }

  healthCheck = each.value.healthcheck_on ? {
    command     = local.container_healthcheck_command
    interval    = 60
    timeout     = 5
    retries     = 6
    startPeriod = 60
  } : null
}

module "app_metrics_collector" {
  source  = "terraform-aws-modules/ecs/aws//modules/container-definition"
  version = "6.9.0"

  for_each = var.enable_app_metrics ? { for service, config in local.services : service => config if config.enabled && service != "migration" } : {}

  name      = "otel-collector"
  image     = var.app_metrics_collector_image
  essential = false
  cpu       = 64
  memory    = 256

  create_cloudwatch_log_group = false

  environment = [
    { name = "AOT_CONFIG_CONTENT", value = local.app_metrics_config[each.key] },
  ]

  readonlyRootFilesystem = false
  logConfiguration = {
    logDriver = "awslogs"
    options = {
      awslogs-group         = aws_cloudwatch_log_group.fineract.name
      awslogs-region        = var.aws_region
      awslogs-stream-prefix = "otel-${each.key}"
    }
  }
}

module "admin_password_container" {
  source  = "terraform-aws-modules/ecs/aws//modules/container-definition"
  version = "6.9.0"

  count = local.admin_password_enabled ? 1 : 0

  name      = "admin-password"
  image     = var.admin_password_sidecar_image
  essential = false
  cpu       = 64
  memory    = 128

  create_cloudwatch_log_group = false

  command = ["sh", "-c", local.admin_password_script]

  environment = [
    { name = "BASE_URL", value = "http://localhost:${var.container_port}" },
    { name = "HEALTH_PATH", value = local.effective_healthcheck_path },
    { name = "TENANT", value = var.fineract_default_tenant },
  ]

  secrets = concat(
    [{ name = "NEW_PASSWORD", valueFrom = var.admin_password_secret_arn }],
    var.enable_admin_password_previous ? [{ name = "PREVIOUS_PASSWORD", valueFrom = var.admin_password_previous_secret_arn }] : []
  )

  readonlyRootFilesystem = false
  logConfiguration = {
    logDriver = "awslogs"
    options = {
      awslogs-group         = aws_cloudwatch_log_group.fineract.name
      awslogs-region        = var.aws_region
      awslogs-stream-prefix = "admin-password"
    }
  }
}

resource "aws_iam_role_policy" "admin_password_secret_read" {
  count = local.admin_password_enabled ? 1 : 0

  name = "${var.name}-admin-password-secret"
  role = module.task_exec_role.name

  lifecycle {
    precondition {
      condition     = var.admin_password_secret_arn != null
      error_message = "admin_password_secret_arn is required when enable_admin_password_rotation is true."
    }
    precondition {
      condition     = !var.enable_admin_password_previous || var.admin_password_previous_secret_arn != null
      error_message = "admin_password_previous_secret_arn is required when enable_admin_password_previous is true."
    }
  }

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = compact([var.admin_password_secret_arn, var.enable_admin_password_previous ? var.admin_password_previous_secret_arn : null])
    }]
  })
}

# One-off migration task (Liquibase only). Not an ECS service: run it with
# `aws ecs run-task` (see output.migration_run_command) before rolling out services.
resource "aws_ecs_task_definition" "migration" {
  count = local.migration_enabled ? 1 : 0

  family                   = "${var.name}-migration"
  cpu                      = var.instances.migration.cpu
  memory                   = var.instances.migration.memory
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  execution_role_arn       = module.task_exec_role.arn
  task_role_arn            = var.create_task_role ? null : var.task_role_arn

  container_definitions = jsonencode([module.ecs_container_definition["migration"].container_definition])

  tags = local.tags
}

resource "aws_iam_role_policy" "caller_task_role_exec" {
  count = !var.create_task_role && var.enable_execute_command ? 1 : 0

  name = "${var.name}-ecs-exec"
  role = element(split("/", var.task_role_arn), length(split("/", var.task_role_arn)) - 1)

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "ssmmessages:CreateControlChannel",
        "ssmmessages:CreateDataChannel",
        "ssmmessages:OpenControlChannel",
        "ssmmessages:OpenDataChannel",
      ]
      Resource = "*"
    }]
  })
}

resource "aws_iam_role_policy" "app_metrics_logs" {
  for_each = var.enable_app_metrics && var.create_task_role ? module.app_metrics_collector : {}

  name = "${var.name}-app-metrics-logs"
  role = module.ecs_services[each.key].tasks_iam_role_name

  policy = local.app_metrics_logs_policy
}

resource "aws_iam_role_policy" "caller_task_role_app_metrics" {
  count = var.enable_app_metrics && !var.create_task_role ? 1 : 0

  name = "${var.name}-app-metrics-logs"
  role = element(split("/", var.task_role_arn), length(split("/", var.task_role_arn)) - 1)

  policy = local.app_metrics_logs_policy
}
