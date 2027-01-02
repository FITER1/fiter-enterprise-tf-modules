locals {
  tags = merge(
    var.tags,
    {
      Name = var.name
    }
  )

  listener_protocol = var.enable_https ? "HTTPS" : "HTTP"
  listener_port     = var.enable_https ? 443 : 80

  # With a certificate port 80 only redirects to HTTPS; without one it serves
  # the application. Either way port 80 is open on the ALB.
  alb_ingress_rules = var.enable_https ? ["http-80-tcp", "https-443-tcp"] : ["http-80-tcp"]

  http_redirect_listener = var.enable_https ? {
    http_redirect = {
      port     = 80
      protocol = "HTTP"
      redirect = {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }
  } : {}

  container_name = "fineract"

  common_env = { for key, value in var.env : key => tostring(value) }

  database_driver_class = {
    mysql      = "com.mysql.cj.jdbc.Driver"
    postgresql = "org.postgresql.Driver"
    mariadb    = "org.mariadb.jdbc.Driver"
  }[var.database_engine]

  db_env = {
    FINERACT_DEFAULT_TENANTDB_HOSTNAME       = var.database_host
    FINERACT_DEFAULT_TENANTDB_PORT           = tostring(var.database_port)
    FINERACT_DEFAULT_TENANTDB_NAME           = var.fineract_default_tenant_db
    FINERACT_DEFAULT_TENANTDB_IDENTIFIER     = var.fineract_default_tenant
    FINERACT_HIKARI_DRIVER_SOURCE_CLASS_NAME = local.database_driver_class
    DRIVERCLASS_NAME                         = local.database_driver_class
    FINERACT_HIKARI_JDBC_URL                 = var.database_host != "" ? "jdbc:${var.database_engine}://${var.database_host}:${var.database_port}/${var.fineract_tenant_db}" : ""
  }

  reader_enabled        = var.instances.reader.enabled
  batch_manager_enabled = var.instances.batchmanager.enabled
  batch_worker_enabled  = var.instances.batchworker.enabled
  migration_enabled     = var.instances.migration.enabled
  job_enabled           = local.batch_manager_enabled || local.batch_worker_enabled

  all_other_instances_disabled = !local.reader_enabled && !local.batch_manager_enabled && !local.batch_worker_enabled

  mode_env_writer = {
    FINERACT_MODE_READ_ENABLED          = "true"
    FINERACT_MODE_WRITE_ENABLED         = "true"
    FINERACT_MODE_BATCH_WORKER_ENABLED  = "false"
    FINERACT_MODE_BATCH_MANAGER_ENABLED = "false"
  }

  mode_env_writer_all = {
    FINERACT_MODE_READ_ENABLED          = "true"
    FINERACT_MODE_WRITE_ENABLED         = "true"
    FINERACT_MODE_BATCH_WORKER_ENABLED  = "true"
    FINERACT_MODE_BATCH_MANAGER_ENABLED = "true"
  }

  mode_env_reader = {
    FINERACT_MODE_READ_ENABLED          = "true"
    FINERACT_MODE_WRITE_ENABLED         = "false"
    FINERACT_MODE_BATCH_WORKER_ENABLED  = "false"
    FINERACT_MODE_BATCH_MANAGER_ENABLED = "false"
  }

  mode_env_batch_manager = {
    FINERACT_MODE_READ_ENABLED          = "false"
    FINERACT_MODE_WRITE_ENABLED         = "false"
    FINERACT_MODE_BATCH_WORKER_ENABLED  = "false"
    FINERACT_MODE_BATCH_MANAGER_ENABLED = "true"
  }

  mode_env_batch_worker = {
    FINERACT_MODE_READ_ENABLED          = "false"
    FINERACT_MODE_WRITE_ENABLED         = "false"
    FINERACT_MODE_BATCH_WORKER_ENABLED  = "true"
    FINERACT_MODE_BATCH_MANAGER_ENABLED = local.batch_manager_enabled ? "false" : "true"
  }

  writer_mode_env          = local.all_other_instances_disabled ? local.mode_env_writer_all : local.mode_env_writer
  writer_liquibase_enabled = local.migration_enabled ? "false" : "true"

  env_writer = merge(
    local.common_env,
    local.db_env,
    { for key, value in var.instances.writer.env : key => tostring(value) },
    local.writer_mode_env,
    { FINERACT_LIQUIBASE_ENABLED = local.writer_liquibase_enabled }
  )

  env_reader = merge(
    local.common_env,
    local.db_env,
    { for key, value in var.instances.reader.env : key => tostring(value) },
    local.mode_env_reader,
    { FINERACT_LIQUIBASE_ENABLED = "false" }
  )

  env_batch_manager = merge(
    local.common_env,
    local.db_env,
    { for key, value in var.instances.batchmanager.env : key => tostring(value) },
    local.mode_env_batch_manager,
    { FINERACT_LIQUIBASE_ENABLED = "false" }
  )

  env_batch_worker = merge(
    local.common_env,
    local.db_env,
    { for key, value in var.instances.batchworker.env : key => tostring(value) },
    local.mode_env_batch_worker,
    { FINERACT_LIQUIBASE_ENABLED = "false" }
  )

  env_migration = merge(
    local.common_env,
    local.db_env,
    { for key, value in var.instances.migration.env : key => tostring(value) },
    {
      SPRING_PROFILES_ACTIVE     = "liquibase-only"
      FINERACT_LIQUIBASE_ENABLED = "true"
    }
  )


  desired_count_writer        = max(1, var.instances.writer.replicas)
  desired_count_reader        = local.reader_enabled ? var.instances.reader.replicas : 0
  desired_count_batch_manager = local.batch_manager_enabled ? 1 : 0
  desired_count_batch_worker  = local.batch_worker_enabled ? (local.batch_manager_enabled ? var.instances.batchworker.replicas : 1) : 0
  desired_count_migration     = local.migration_enabled ? 1 : 0

  worker_autoscaling_enabled = local.batch_worker_enabled && local.batch_manager_enabled && var.instances.batchworker.autoscaling_enabled

  effective_healthcheck_path = var.enable_app_metrics ? var.app_metrics_healthcheck_path : var.healthcheck_path

  container_healthcheck_command = coalesce(
    var.container_healthcheck_command,
    ["CMD-SHELL", "wget -q -O /dev/null 'http://localhost:${var.container_port}${local.effective_healthcheck_path}' || exit 1"]
  )

  # Lower number is evaluated first: /jobs* must precede the reader GET/HEAD rule.
  # Neither value reuses the pre-swap 10/20, so in-place priority updates can't hit PriorityInUse.
  listener_rule_priority = {
    batch_jobs = 5
    reader_get = 15
    writer     = 50
  }

  app_metrics_log_group_name = "/ecs/${var.name}/metrics"
  app_metrics_namespace      = coalesce(var.app_metrics_namespace, "Fineract/${var.name}")

  app_metrics_env = var.enable_app_metrics ? {
    MANAGEMENT_SERVER_PORT                              = tostring(var.app_metrics_management_port)
    MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_INCLUDE         = "*"
    MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_ADDITIONAL_PATH = "server:/healthz"
  } : {}

  app_metrics_config = {
    for service, config in local.services : service => yamlencode({
      receivers = {
        prometheus = {
          config = {
            scrape_configs = [{
              job_name        = "fineract"
              scrape_interval = "60s"
              metrics_path    = "/actuator/prometheus"
              metric_relabel_configs = [{
                source_labels = ["__name__"]
                action        = "keep"
                regex         = "jvm_memory_used_bytes|jvm_gc_pause_seconds(_count|_sum|_max)|jvm_threads_live_threads|process_cpu_usage|hikaricp_connections_(active|pending|timeout_total)|fineract_tenants_.*_hikaricp_connections_(active|pending|timeout_total)|http_server_requests_seconds(_count|_sum|_max)"
              }]
              static_configs = [{
                targets = ["localhost:${var.app_metrics_management_port}"]
                labels  = { service = service }
              }]
            }]
          }
        }
      }
      processors = {
        resource_detection = {
          detectors = ["ecs"]
          timeout   = "2s"
        }
      }
      exporters = {
        awsemf = {
          namespace               = local.app_metrics_namespace
          region                  = var.aws_region
          log_group_name          = local.app_metrics_log_group_name
          log_stream_name         = "${service}/{TaskId}"
          dimension_rollup_option = "NoDimensionRollup"
          metric_declarations = [
            { dimensions = [["service", "area"]], metric_name_selectors = ["jvm_memory_used_bytes"] },
            { dimensions = [["service", "gc"]], metric_name_selectors = ["jvm_gc_pause_seconds", "jvm_gc_pause_seconds_max"] },
            { dimensions = [["service"]], metric_name_selectors = ["jvm_threads_live_threads", "process_cpu_usage"] },
            {
              dimensions = [["service", "pool"]]
              metric_name_selectors = [
                "hikaricp_connections_active",
                "hikaricp_connections_pending",
                "hikaricp_connections_timeout_total",
                "^fineract_tenants_.*_hikaricp_connections_(active|pending|timeout_total)",
              ]
            },
            { dimensions = [["service", "outcome", "status"]], metric_name_selectors = ["http_server_requests_seconds", "http_server_requests_seconds_max"] },
          ]
        }
      }
      service = {
        pipelines = {
          metrics = {
            receivers  = ["prometheus"]
            processors = ["resource_detection"]
            exporters  = ["awsemf"]
          }
        }
      }
    }) if config.enabled && service != "migration"
  }

  app_metrics_logs_policy = var.enable_app_metrics ? jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Action = [
        "logs:CreateLogStream",
        "logs:PutLogEvents",
        "logs:DescribeLogStreams",
      ]
      Resource = [
        aws_cloudwatch_log_group.app_metrics[0].arn,
        "${aws_cloudwatch_log_group.app_metrics[0].arn}:*",
      ]
    }]
  }) : null

  fineract_path_patterns = ["/fineract-provider", "/fineract-provider/*"]

  services = {
    writer = {
      enabled             = true
      desired_count       = local.desired_count_writer
      cpu                 = var.instances.writer.cpu
      memory              = var.instances.writer.memory
      env                 = local.env_writer
      attach_lb           = true
      target_group        = "writer"
      healthcheck_on      = true
      autoscaling_enabled = var.instances.writer.autoscaling_enabled
      autoscaling_min     = var.instances.writer.minReplicas
      autoscaling_max     = var.instances.writer.maxReplicas
      autoscaling_cpu     = var.instances.writer.targetCPUUtilizationPercentage
      autoscaling_memory  = var.instances.writer.targetMemoryUtilizationPercentage
    }
    reader = {
      enabled             = local.reader_enabled
      desired_count       = local.desired_count_reader
      cpu                 = var.instances.reader.cpu
      memory              = var.instances.reader.memory
      env                 = local.env_reader
      attach_lb           = local.reader_enabled
      target_group        = "reader"
      healthcheck_on      = true
      autoscaling_enabled = local.reader_enabled && var.instances.reader.autoscaling_enabled
      autoscaling_min     = var.instances.reader.minReplicas
      autoscaling_max     = var.instances.reader.maxReplicas
      autoscaling_cpu     = var.instances.reader.targetCPUUtilizationPercentage
      autoscaling_memory  = var.instances.reader.targetMemoryUtilizationPercentage
    }
    batch_manager = {
      enabled             = local.batch_manager_enabled
      desired_count       = local.desired_count_batch_manager
      cpu                 = var.instances.batchmanager.cpu
      memory              = var.instances.batchmanager.memory
      env                 = local.env_batch_manager
      attach_lb           = local.batch_manager_enabled
      target_group        = "batch"
      healthcheck_on      = true
      autoscaling_enabled = false
      autoscaling_min     = 1
      autoscaling_max     = 1
      autoscaling_cpu     = 90
      autoscaling_memory  = 90
    }
    batch_worker = {
      enabled             = local.batch_worker_enabled
      desired_count       = local.desired_count_batch_worker
      cpu                 = var.instances.batchworker.cpu
      memory              = var.instances.batchworker.memory
      env                 = local.env_batch_worker
      attach_lb           = local.batch_worker_enabled && !local.batch_manager_enabled
      target_group        = local.batch_manager_enabled ? null : "batch"
      healthcheck_on      = true
      autoscaling_enabled = local.worker_autoscaling_enabled
      autoscaling_min     = var.instances.batchworker.minReplicas
      autoscaling_max     = var.instances.batchworker.maxReplicas
      autoscaling_cpu     = var.instances.batchworker.targetCPUUtilizationPercentage
      autoscaling_memory  = var.instances.batchworker.targetMemoryUtilizationPercentage
    }
    migration = {
      enabled             = local.migration_enabled
      desired_count       = local.desired_count_migration
      cpu                 = var.instances.migration.cpu
      memory              = var.instances.migration.memory
      env                 = local.env_migration
      attach_lb           = false
      target_group        = null
      healthcheck_on      = false
      autoscaling_enabled = false
      autoscaling_min     = 1
      autoscaling_max     = 1
      autoscaling_cpu     = 90
      autoscaling_memory  = 90
    }
  }

  health_check_grace_period_seconds = { for key, svc in local.services : key => svc.attach_lb ? var.health_check_grace_period_seconds : null }

  admin_password_enabled = var.enable_admin_password_rotation

  admin_password_script = <<-EOT
    B="$BASE_URL/fineract-provider/api/v1"
    log() { echo "admin-password: $*"; }
    cu() { curl -s --connect-timeout 5 --max-time 30 "$@"; }
    login() {
      P="$1" jq -n '{username:"mifos",password:env.P}' | cu -o /tmp/auth.json -w '%%{http_code}' \
        -H "Fineract-Platform-TenantId: $TENANT" -H 'Content-Type: application/json' -d @- "$B/authentication"
    }
    change() {
      uid=$(jq -r '.userId // empty' /tmp/auth.json)
      [ -n "$uid" ] || { log "no userId in authentication response"; return 1; }
      printf 'Authorization: Basic %s' "$(printf 'mifos:%s' "$1" | base64 | tr -d '\n')" > /tmp/hdr
      code=$(P="$NEW_PASSWORD" jq -n '{password:env.P,repeatPassword:env.P}' | cu -o /dev/null -w '%%{http_code}' -X PUT \
        -H "Fineract-Platform-TenantId: $TENANT" -H 'Content-Type: application/json' -H @/tmp/hdr -d @- "$B/users/$uid")
      rm -f /tmp/hdr
      [ "$code" = 200 ] || { log "password update returned HTTP $code"; return 1; }
      [ "$(login "$NEW_PASSWORD")" = 200 ] || { log "new password does not log in after update"; return 1; }
    }
    attempt() {
      transient=0
      code=$(login "$NEW_PASSWORD")
      if [ "$code" = 200 ]; then log "already rotated"; return 0; fi
      [ "$code" = 401 ] || transient=1
      for old in password "$PREVIOUS_PASSWORD"; do
        [ -n "$old" ] || continue
        code=$(login "$old")
        if [ "$code" = 200 ]; then
          change "$old" && { log "mifos password updated"; return 0; }
          transient=1
        elif [ "$code" != 401 ]; then
          transient=1
        fi
      done
      [ "$transient" = 0 ] && return 2
      return 1
    }
    n=0
    until [ "$(cu -o /dev/null -w '%%{http_code}' "$BASE_URL$HEALTH_PATH")" = 200 ]; do
      n=$((n + 1))
      [ "$n" -le 90 ] || { log "Fineract not healthy after 90 attempts"; exit 1; }
      sleep 10
    done
    i=1
    while [ "$i" -le 5 ]; do
      attempt; rc=$?
      [ "$rc" = 0 ] && exit 0
      [ "$rc" = 2 ] && break
      log "attempt $i of 5 failed transiently"
      i=$((i + 1))
      [ "$i" -gt 5 ] || sleep 30
    done
    log "could not set the mifos password (new, default and previous password rejected or Fineract unavailable)"
    exit 1
  EOT
}
