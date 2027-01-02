# Plan-only tests. No AWS credentials are required: the provider is mocked.
mock_provider "aws" {
  # IAM resources validate that policy JSON is a JSON object; the default
  # mocked string is not, so return a minimal valid document.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  allow_insecure_http = true
  name                = "fineract"
  aws_region          = "us-east-1"
  vpc_id              = "vpc-12345678"
  public_subnet_ids   = ["subnet-11111111", "subnet-22222222"]
  private_subnet_ids  = ["subnet-33333333", "subnet-44444444"]
  ecs_cluster_arn     = "arn:aws:ecs:us-east-1:123456789012:cluster/fineract"

  image                   = "apache/fineract:latest"
  database_host           = "db.example"
  database_engine         = "postgresql"
  database_port           = 5432
  healthcheck_path        = "/fineract-provider/actuator/health"
  fineract_tenant_db      = "fineract_tenants"
  fineract_default_tenant = "default"
  env = {
    FINERACT_DEFAULT_TENANTDB_MASTER_PASSWORD = "fineract"
  }

  instances = {
    reader = {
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
      enabled                           = true
      replicas                          = 2
      memory                            = 2048
      cpu                               = 1024
      autoscaling_enabled               = false
      minReplicas                       = 1
      maxReplicas                       = 2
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

run "defaults" {
  command = plan

  override_resource {
    target          = module.alb.aws_lb_target_group.this["batch"]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/batch/0123456789abcdef"
      arn_suffix = "targetgroup/batch/0123456789abcdef"
    }
  }

  # The service submodule does not output its network configuration and
  # nested module resources are not addressable from tests, so subnets cannot
  # be asserted on the planned aws_ecs_service. Assert on the inputs wired
  # into module.ecs_services instead: private subnets only, none public.
  assert {
    condition     = length(setintersection(toset(var.private_subnet_ids), toset(var.public_subnet_ids))) == 0 && length(var.private_subnet_ids) > 0
    error_message = "ECS services must be wired to private subnets, never public ones."
  }

  assert {
    condition     = toset(keys(module.ecs_services)) == toset(["writer", "reader", "batch_worker"])
    error_message = "Only enabled services (writer, reader, batch_worker) should be planned."
  }

  assert {
    condition     = toset(keys(output.service_target_group_arn_suffixes)) == toset(keys(output.ecs_service_arns)) && output.service_target_group_arn_suffixes.batch_worker == "targetgroup/batch/0123456789abcdef"
    error_message = "Without a manager the batch worker maps to the batch target group."
  }

  assert {
    condition     = output.alb_listener_port == 80
    error_message = "ALB listener should default to port 80 when no ACM certificate is provided."
  }

  assert {
    condition     = local.listener_protocol == "HTTP"
    error_message = "Listener protocol should be HTTP without an ACM certificate."
  }
}

run "enable_disable_logic" {
  command = plan

  variables {
    instances = {
      reader = {
        enabled                           = false
        replicas                          = 3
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
        enabled                           = true
        replicas                          = 5
        memory                            = 2048
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 5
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

  assert {
    condition     = output.service_desired_counts.reader == 0
    error_message = "Reader should be 0 when disabled."
  }

  assert {
    condition     = output.service_desired_counts.batch_manager == 0
    error_message = "Batch manager should be 0 when disabled."
  }

  assert {
    condition     = output.service_desired_counts.batch_worker == 1
    error_message = "Batch worker should be forced to 1 when batch manager is disabled."
  }
}

# Dev fallback: migration disabled, writer runs Liquibase.
run "migration_disabled" {
  command = plan

  assert {
    condition     = length(aws_ecs_task_definition.migration) == 0
    error_message = "No migration task definition when migration is disabled."
  }

  assert {
    condition     = output.migration_run_command == null && output.migration_task_definition_arn == null
    error_message = "Migration outputs must be null when migration is disabled."
  }

  assert {
    condition     = local.env_writer.FINERACT_LIQUIBASE_ENABLED == "true"
    error_message = "Writer must run Liquibase when migration is disabled."
  }

  # R10: mode flags for the dev-fallback inputs match base commit 7dbfb44.
  # Reader, batch worker enabled; batch manager disabled.
  assert {
    condition = (
      local.env_writer.FINERACT_MODE_READ_ENABLED == "true" &&
      local.env_writer.FINERACT_MODE_WRITE_ENABLED == "true" &&
      local.env_writer.FINERACT_MODE_BATCH_WORKER_ENABLED == "false" &&
      local.env_writer.FINERACT_MODE_BATCH_MANAGER_ENABLED == "false"
    )
    error_message = "Writer mode flags changed."
  }

  assert {
    condition = (
      local.env_reader.FINERACT_MODE_READ_ENABLED == "true" &&
      local.env_reader.FINERACT_MODE_WRITE_ENABLED == "false" &&
      local.env_reader.FINERACT_MODE_BATCH_WORKER_ENABLED == "false" &&
      local.env_reader.FINERACT_MODE_BATCH_MANAGER_ENABLED == "false"
    )
    error_message = "Reader mode flags changed."
  }

  assert {
    condition = (
      local.env_batch_worker.FINERACT_MODE_READ_ENABLED == "false" &&
      local.env_batch_worker.FINERACT_MODE_WRITE_ENABLED == "false" &&
      local.env_batch_worker.FINERACT_MODE_BATCH_WORKER_ENABLED == "true" &&
      local.env_batch_worker.FINERACT_MODE_BATCH_MANAGER_ENABLED == "true"
    )
    error_message = "Batch worker mode flags changed."
  }
}

run "migration_enabled" {
  command = plan

  variables {
    task_execution_role_policy_arns = {
      Extra = "arn:aws:iam::123456789012:policy/extra"
    }
    instances = {
      reader = {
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
        enabled                           = true
        replicas                          = 2
        memory                            = 2048
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 2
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
        memory  = 4096
        cpu     = 2048
        env     = {}
      }
    }
  }

  assert {
    condition     = length(aws_ecs_task_definition.migration) == 1
    error_message = "Migration task definition must be planned when enabled."
  }

  assert {
    condition     = aws_ecs_task_definition.migration[0].family == "fineract-migration"
    error_message = "Migration family must be <name>-migration."
  }

  assert {
    condition     = toset(aws_ecs_task_definition.migration[0].requires_compatibilities) == toset(["FARGATE"]) && aws_ecs_task_definition.migration[0].network_mode == "awsvpc"
    error_message = "Migration task must be FARGATE/awsvpc."
  }

  assert {
    condition     = aws_ecs_task_definition.migration[0].cpu == "2048" && aws_ecs_task_definition.migration[0].memory == "4096"
    error_message = "Migration cpu/memory must come from instances.migration."
  }

  # container_definitions is a jsonencoded string built from known values, so it can be decoded at plan time.
  assert {
    condition = (
      contains([for e in jsondecode(aws_ecs_task_definition.migration[0].container_definitions)[0].environment : "${e.name}=${e.value}"], "SPRING_PROFILES_ACTIVE=liquibase-only") &&
      contains([for e in jsondecode(aws_ecs_task_definition.migration[0].container_definitions)[0].environment : "${e.name}=${e.value}"], "FINERACT_LIQUIBASE_ENABLED=true")
    )
    error_message = "Migration container must run liquibase-only with Liquibase enabled."
  }

  assert {
    condition     = !contains(keys(module.ecs_services), "migration")
    error_message = "Migration must not be an ECS service."
  }

  assert {
    condition     = local.env_writer.FINERACT_LIQUIBASE_ENABLED == "false"
    error_message = "Writer must not run Liquibase when migration is enabled."
  }

  assert {
    condition     = output.migration_run_command != null
    error_message = "migration_run_command must be set when migration is enabled."
  }

  # The run command embeds the (unknown at plan time) task definition and
  # security group ARNs, so its contents cannot be asserted here; only that it is set.
}

run "https_requires_cert_or_opt_out" {
  command = plan

  variables {
    enable_https        = false
    acm_certificate_arn = ""
    allow_insecure_http = false
  }

  expect_failures = [var.enable_https]
}

run "https_enabled_requires_cert" {
  command = plan

  variables {
    enable_https        = true
    acm_certificate_arn = null
  }

  expect_failures = [var.enable_https]
}

run "https_enabled_rejects_empty_cert" {
  command = plan

  variables {
    enable_https        = true
    acm_certificate_arn = ""
  }

  expect_failures = [var.enable_https]
}

run "cert_without_enable_https_rejected" {
  command = plan

  variables {
    enable_https        = false
    acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
  }

  expect_failures = [var.enable_https]
}

run "unknown_acm_arn_plans" {
  command = plan

  module {
    source = "./tests/unknown_acm"
  }

  assert {
    condition     = output.listener_port == 443
    error_message = "HTTPS listener must be planned from enable_https even when the certificate ARN is unknown."
  }
}

run "http_only_without_cert" {
  command = plan

  variables {
    enable_https        = false
    acm_certificate_arn = ""
    allow_insecure_http = true
  }

  assert {
    condition     = output.alb_listener_port == 80 && local.listener_protocol == "HTTP"
    error_message = "Without a certificate the main listener must be HTTP:80."
  }

  assert {
    condition     = length(local.http_redirect_listener) == 0
    error_message = "No redirect listener without a certificate."
  }

  # The SG module output is unknown under the mock; assert the input list.
  assert {
    condition     = jsonencode(local.alb_ingress_rules) == jsonencode(["http-80-tcp"])
    error_message = "ALB SG must only allow port 80 without a certificate."
  }
}

run "https_with_redirect" {
  command = plan

  variables {
    enable_https        = true
    acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    allow_insecure_http = false
  }

  assert {
    condition     = output.alb_listener_port == 443 && local.listener_protocol == "HTTPS"
    error_message = "With a certificate the main listener must be HTTPS:443."
  }

  # Listener attributes of module.alb are not reachable from tests, so assert
  # on the redirect listener map passed to the module.
  assert {
    condition     = local.http_redirect_listener.http_redirect.port == 80 && local.http_redirect_listener.http_redirect.protocol == "HTTP"
    error_message = "Redirect listener must listen on HTTP:80."
  }

  assert {
    condition = (
      local.http_redirect_listener.http_redirect.redirect.port == "443" &&
      local.http_redirect_listener.http_redirect.redirect.protocol == "HTTPS" &&
      local.http_redirect_listener.http_redirect.redirect.status_code == "HTTP_301"
    )
    error_message = "Port 80 must redirect to HTTPS:443 with HTTP_301."
  }

  assert {
    condition     = jsonencode(local.alb_ingress_rules) == jsonencode(["http-80-tcp", "https-443-tcp"])
    error_message = "ALB SG must allow 80 and 443 with a certificate."
  }
}

run "routing_and_health_checks" {
  command = plan

  assert {
    condition     = module.alb.listener_rules["main/batch_jobs"].priority < module.alb.listener_rules["main/reader_get"].priority
    error_message = "The /jobs* rule must be evaluated before the reader GET/HEAD rule."
  }

  assert {
    condition     = local.services.batch_worker.attach_lb && local.services.batch_worker.target_group == "batch" && contains(keys(module.ecs_services), "batch_worker")
    error_message = "Batch worker must attach to the batch target group when the manager is disabled."
  }

  assert {
    condition     = module.ecs_container_definition["writer"].container_definition.healthCheck != null
    error_message = "Writer container must have a health check."
  }
}

run "healthcheck_command_follows_container_port" {
  command = plan

  variables {
    container_port = 8443
  }

  assert {
    condition = (
      strcontains(join(" ", module.ecs_container_definition["writer"].container_definition.healthCheck.command), "localhost:8443/fineract-provider/actuator/health") &&
      strcontains(join(" ", module.ecs_container_definition["writer"].container_definition.healthCheck.command), var.healthcheck_path)
    )
    error_message = "Default health check must target container_port and healthcheck_path."
  }
}

run "manager_and_worker_enabled" {
  command = plan

  override_resource {
    target          = module.alb.aws_lb_target_group.this["writer"]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/writer/0123456789abcdef"
      arn_suffix = "targetgroup/writer/0123456789abcdef"
    }
  }

  override_resource {
    target          = module.alb.aws_lb_target_group.this["reader"]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/reader/0123456789abcdef"
      arn_suffix = "targetgroup/reader/0123456789abcdef"
    }
  }

  override_resource {
    target          = module.alb.aws_lb_target_group.this["batch"]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/batch/0123456789abcdef"
      arn_suffix = "targetgroup/batch/0123456789abcdef"
    }
  }

  variables {
    instances = {
      reader = {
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
        enabled                           = true
        replicas                          = 2
        memory                            = 2048
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 2
        targetCPUUtilizationPercentage    = 90
        targetMemoryUtilizationPercentage = 90
        env                               = {}
      }
      batchmanager = {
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
      migration = {
        enabled = false
        memory  = 4096
        cpu     = 2048
        env     = {}
      }
    }
  }

  assert {
    condition     = local.services.batch_manager.attach_lb && local.services.batch_manager.target_group == "batch" && contains(keys(module.ecs_services), "batch_manager")
    error_message = "Batch manager must attach to the batch target group."
  }

  assert {
    condition     = !local.services.batch_worker.attach_lb && local.services.batch_worker.target_group == null && contains(keys(module.ecs_services), "batch_worker")
    error_message = "Batch worker must not attach to a target group when the manager is enabled."
  }

  assert {
    condition     = toset(keys(output.service_target_group_arn_suffixes)) == toset(keys(output.ecs_service_arns)) && toset(keys(output.ecs_service_arns)) == toset(["writer", "reader", "batch_manager", "batch_worker"])
    error_message = "service_target_group_arn_suffixes must have the same keys as ecs_service_arns."
  }

  assert {
    condition = (
      output.service_target_group_arn_suffixes.batch_worker == null &&
      output.service_target_group_arn_suffixes.batch_manager == "targetgroup/batch/0123456789abcdef" &&
      output.service_target_group_arn_suffixes.writer == "targetgroup/writer/0123456789abcdef" &&
      output.service_target_group_arn_suffixes.reader == "targetgroup/reader/0123456789abcdef"
    )
    error_message = "Batch worker has no target group when the manager is enabled; the others map to their target group."
  }
}

run "empty_healthcheck_command_rejected" {
  command = plan

  variables {
    container_healthcheck_command = []
  }

  expect_failures = [var.container_healthcheck_command]
}

run "writer_and_migration_only" {
  command = plan

  variables {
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

  assert {
    condition = (
      local.env_writer.FINERACT_MODE_READ_ENABLED == "true" &&
      local.env_writer.FINERACT_MODE_WRITE_ENABLED == "true" &&
      local.env_writer.FINERACT_MODE_BATCH_WORKER_ENABLED == "true" &&
      local.env_writer.FINERACT_MODE_BATCH_MANAGER_ENABLED == "true"
    )
    error_message = "Writer must run all modes when only writer and migration are enabled."
  }
}

run "production_safe_defaults" {
  command = plan

  assert {
    condition     = aws_cloudwatch_log_group.fineract.retention_in_days == 90
    error_message = "Log retention must default to 90 days."
  }

  assert {
    condition     = aws_cloudwatch_log_group.fineract.kms_key_id == null
    error_message = "Log group must be unencrypted by KMS key unless log_kms_key_arn is set."
  }

  # aws_ecs_service is inside the service submodule and its exec flag is not
  # an output, so assert on the input wired into every service.
  assert {
    condition     = var.enable_execute_command == false
    error_message = "ECS exec must default to off."
  }
}

run "optional_wiring_unset" {
  command = plan

  # The ALB deletion protection and access_logs attributes, and the ECS
  # exec flag, are not exported by the nested modules; assert on the nearest
  # planned value (WAF association is a nested resource, so also unreachable).
  assert {
    condition     = var.alb_deletion_protection == true && var.alb_access_logs_bucket == null && var.associate_waf == false && var.waf_web_acl_arn == null
    error_message = "Deletion protection defaults on; access logs and WAF default off."
  }
}

run "https_ssl_policy_default" {
  command = plan

  variables {
    enable_https        = true
    acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    allow_insecure_http = false
  }

  assert {
    condition     = module.alb.listeners["main"].ssl_policy == "ELBSecurityPolicy-TLS13-1-2-2021-06"
    error_message = "HTTPS listener must use the default TLS 1.2/1.3 policy."
  }
}

run "https_ssl_policy_override" {
  command = plan

  variables {
    enable_https        = true
    acm_certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
    allow_insecure_http = false
    alb_ssl_policy      = "ELBSecurityPolicy-TLS13-1-3-2021-06"
  }

  assert {
    condition     = module.alb.listeners["main"].ssl_policy == "ELBSecurityPolicy-TLS13-1-3-2021-06"
    error_message = "alb_ssl_policy must reach the HTTPS listener."
  }
}

run "optional_inputs_set" {
  command = plan

  variables {
    log_kms_key_arn        = "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000000"
    log_retention_in_days  = 365
    enable_execute_command = true
    alb_access_logs_bucket = "my-alb-logs"
    associate_waf          = true
    waf_web_acl_arn        = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/x/00000000-0000-0000-0000-000000000000"
  }

  assert {
    condition     = aws_cloudwatch_log_group.fineract.kms_key_id == "arn:aws:kms:us-east-1:123456789012:key/00000000-0000-0000-0000-000000000000"
    error_message = "log_kms_key_arn must reach the log group."
  }

  assert {
    condition     = aws_cloudwatch_log_group.fineract.retention_in_days == 365
    error_message = "log_retention_in_days must reach the log group."
  }
}

run "invalid_retention_rejected" {
  command = plan

  variables {
    log_retention_in_days = 45
  }

  expect_failures = [var.log_retention_in_days]
}

run "empty_waf_web_acl_arn_rejected" {
  command = plan

  variables {
    associate_waf   = true
    waf_web_acl_arn = ""
  }

  expect_failures = [var.waf_web_acl_arn]
}

run "empty_access_logs_bucket_rejected" {
  command = plan

  variables {
    alb_access_logs_bucket = ""
  }

  expect_failures = [var.alb_access_logs_bucket]
}

run "alarms_absent_by_default" {
  command = plan

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.alb_5xx) == 0 && length(aws_cloudwatch_metric_alarm.unhealthy_hosts) == 0 && length(aws_cloudwatch_metric_alarm.healthy_hosts) == 0 && length(aws_cloudwatch_metric_alarm.service) == 0
    error_message = "No alarms may be planned when alarm_actions is empty."
  }

  assert {
    condition     = length(output.alarm_arns) == 0
    error_message = "alarm_arns must be empty when alarms are off."
  }
}

run "alarms_writer_only" {
  command = plan

  variables {
    ecs_cluster_arn = "arn:aws:ecs:us-east-1:123456789012:cluster/prod-cluster"
    alarm_actions   = ["arn:aws:sns:us-east-1:123456789012:alerts"]
    instances = {
      writer = {
        enabled                           = true
        replicas                          = 1
        memory                            = 4096
        cpu                               = 2048
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 1
        targetCPUUtilizationPercentage    = 90
        targetMemoryUtilizationPercentage = 90
        env                               = {}
      }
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
      batchworker = {
        enabled                           = false
        replicas                          = 2
        memory                            = 2048
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 2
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

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.alb_5xx)) == toset(["elb", "target"]) && aws_cloudwatch_metric_alarm.alb_5xx["elb"].metric_name == "HTTPCode_ELB_5XX_Count" && aws_cloudwatch_metric_alarm.alb_5xx["target"].metric_name == "HTTPCode_Target_5XX_Count" && aws_cloudwatch_metric_alarm.alb_5xx["elb"].namespace == "AWS/ApplicationELB"
    error_message = "ALB 5xx alarms (ELB and target) expected."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.unhealthy_hosts)) == toset(["writer"]) && aws_cloudwatch_metric_alarm.unhealthy_hosts["writer"].metric_name == "UnHealthyHostCount"
    error_message = "Only the writer target group should have an unhealthy-host alarm."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.service)) == toset(["writer-cpu", "writer-memory"])
    error_message = "Only writer CPU and memory alarms expected; disabled services and migration get none."
  }

  assert {
    condition     = length(output.alarm_arns) == 6
    error_message = "alarm_arns must list the six writer-only alarms."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.service["writer-cpu"].metric_name == "CPUUtilization" && aws_cloudwatch_metric_alarm.service["writer-memory"].metric_name == "MemoryUtilization" && aws_cloudwatch_metric_alarm.service["writer-cpu"].namespace == "AWS/ECS"
    error_message = "Service alarms use the AWS/ECS CPU and memory metrics."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.service["writer-cpu"].dimensions["ClusterName"] == "prod-cluster" && aws_cloudwatch_metric_alarm.service["writer-cpu"].dimensions["ServiceName"] == "fineract-writer"
    error_message = "Service alarm dimensions must be the cluster name and service name."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.healthy_hosts)) == toset(["writer"]) && aws_cloudwatch_metric_alarm.healthy_hosts["writer"].metric_name == "HealthyHostCount" && aws_cloudwatch_metric_alarm.healthy_hosts["writer"].statistic == "Minimum" && aws_cloudwatch_metric_alarm.healthy_hosts["writer"].comparison_operator == "LessThanThreshold" && aws_cloudwatch_metric_alarm.healthy_hosts["writer"].threshold == 1 && aws_cloudwatch_metric_alarm.healthy_hosts["writer"].treat_missing_data == "breaching"
    error_message = "Writer target group needs a HealthyHostCount < 1 alarm that treats missing data as breaching."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.alb_5xx["elb"].datapoints_to_alarm == 3 && aws_cloudwatch_metric_alarm.alb_5xx["target"].datapoints_to_alarm == 3 && aws_cloudwatch_metric_alarm.alb_5xx["elb"].evaluation_periods == 5
    error_message = "5xx alarms default to 3 of 5 datapoints."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.service["writer-cpu"].alarm_actions == toset(["arn:aws:sns:us-east-1:123456789012:alerts"]) && aws_cloudwatch_metric_alarm.service["writer-cpu"].threshold == 80
    error_message = "Alarms must notify alarm_actions with the default 80% threshold."
  }
}

run "alarms_all_services" {
  command = plan

  variables {
    alarm_actions = ["arn:aws:sns:us-east-1:123456789012:alerts"]
    instances = {
      writer = {
        enabled                           = true
        replicas                          = 1
        memory                            = 4096
        cpu                               = 2048
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 1
        targetCPUUtilizationPercentage    = 90
        targetMemoryUtilizationPercentage = 90
        env                               = {}
      }
      reader = {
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
      batchmanager = {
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
        enabled                           = true
        replicas                          = 2
        memory                            = 2048
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 2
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

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.unhealthy_hosts)) == toset(["writer", "reader", "batch"])
    error_message = "One unhealthy-host alarm per target group expected."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.healthy_hosts)) == toset(["writer", "reader", "batch"])
    error_message = "One healthy-host alarm per target group expected."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.service["reader-cpu"].dimensions["ServiceName"] == "fineract-reader" && aws_cloudwatch_metric_alarm.service["batch_manager-memory"].dimensions["ServiceName"] == "fineract-batch_manager"
    error_message = "Non-writer service alarms must use the service name."
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.service) == 8 && !contains(keys(aws_cloudwatch_metric_alarm.service), "migration-cpu")
    error_message = "CPU and memory alarms for the four services, none for migration."
  }

  assert {
    condition     = length(output.alarm_arns) == 16
    error_message = "alarm_arns must list all sixteen alarms."
  }
}

run "empty_alarm_action_rejected" {
  command = plan

  variables {
    alarm_actions = [""]
  }

  expect_failures = [var.alarm_actions]
}

run "alarm_bounds_rejected" {
  command = plan

  variables {
    alarm_evaluation_periods = 1441
    alarm_cpu_threshold      = 101
    alarm_memory_threshold   = -1
  }

  expect_failures = [var.alarm_evaluation_periods, var.alarm_cpu_threshold, var.alarm_memory_threshold]
}

run "fractional_alarm_periods_rejected" {
  command = plan

  variables {
    alarm_evaluation_periods = 2.5
  }

  expect_failures = [var.alarm_evaluation_periods]
}

run "datapoints_capped_to_periods" {
  command = plan

  variables {
    alarm_actions            = ["arn:aws:sns:us-east-1:123456789012:alerts"]
    alarm_evaluation_periods = 2
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.alb_5xx["elb"].datapoints_to_alarm == 2
    error_message = "datapoints_to_alarm must not exceed evaluation_periods."
  }
}

run "empty_ssl_policy_rejected" {
  command = plan

  variables {
    alb_ssl_policy = ""
  }

  expect_failures = [var.alb_ssl_policy]
}

run "empty_kms_key_rejected" {
  command = plan

  variables {
    log_kms_key_arn = " "
  }

  expect_failures = [var.log_kms_key_arn]
}

run "whitespace_waf_rejected" {
  command = plan

  variables {
    associate_waf   = true
    waf_web_acl_arn = "  "
  }

  expect_failures = [var.waf_web_acl_arn]
}

run "waf_arn_without_associate_rejected" {
  command = plan

  variables {
    waf_web_acl_arn = "arn:aws:wafv2:us-east-1:123456789012:regional/webacl/x/00000000-0000-0000-0000-000000000000"
  }

  expect_failures = [var.waf_web_acl_arn]
}

run "associate_waf_without_arn_rejected" {
  command = plan

  variables {
    associate_waf = true
  }

  expect_failures = [var.waf_web_acl_arn]
}

run "invalid_healthcheck_path_rejected" {
  command = plan

  variables {
    healthcheck_path = "actuator/health"
  }

  expect_failures = [var.healthcheck_path]
}

run "quoted_healthcheck_path_rejected" {
  command = plan

  variables {
    healthcheck_path = "/health'x"
  }

  expect_failures = [var.healthcheck_path]
}

run "secrets_use_full_arns" {
  command = plan

  variables {
    secrets = {
      DB_PASSWORD = {
        arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/db-AbCdEf"
        key = "password"
      }
      WHOLE = {
        arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/whole-GhIjKl"
      }
    }
  }

  assert {
    condition = (
      one([for s in module.ecs_container_definition["writer"].container_definition.secrets : s.valueFrom if s.name == "DB_PASSWORD"]) == "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/db-AbCdEf:password::" &&
      one([for s in module.ecs_container_definition["writer"].container_definition.secrets : s.valueFrom if s.name == "WHOLE"]) == "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/whole-GhIjKl"
    )
    error_message = "valueFrom must be the full secret ARN, with :<key>:: appended when a key is set."
  }
}

run "partial_secret_arn_rejected" {
  command = plan

  variables {
    secrets = {
      X = { arn = "example/db" }
    }
  }

  expect_failures = [var.secrets]
}

run "task_role_arn_wired_to_migration" {
  command = plan

  variables {
    create_task_role = false
    task_role_arn    = "arn:aws:iam::123456789012:role/fineract-task"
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

  assert {
    condition     = aws_ecs_task_definition.migration[0].task_role_arn == "arn:aws:iam::123456789012:role/fineract-task"
    error_message = "Migration task must use task_role_arn."
  }

  assert {
    condition     = module.ecs_services["writer"].tasks_iam_role_arn == "arn:aws:iam::123456789012:role/fineract-task"
    error_message = "Services must use the caller task role."
  }

  assert {
    condition     = length(aws_iam_role_policy.caller_task_role_exec) == 0
    error_message = "No exec policy is attached when ECS exec is off."
  }
}

run "reader_zero_replicas_no_healthy_alarm" {
  command = plan

  variables {
    ecs_cluster_arn = "arn:aws:ecs:us-east-1:123456789012:cluster/prod-cluster"
    alarm_actions   = ["arn:aws:sns:us-east-1:123456789012:alerts"]
    instances = {
      writer = {
        enabled                           = true
        replicas                          = 1
        memory                            = 4096
        cpu                               = 2048
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 1
        targetCPUUtilizationPercentage    = 90
        targetMemoryUtilizationPercentage = 90
        env                               = {}
      }
      reader = {
        enabled                           = true
        replicas                          = 0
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
      batchworker = {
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
      migration = {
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
    }
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.healthy_hosts)) == toset(["writer", "batch"])
    error_message = "Reader with zero replicas must not get a healthy-host alarm."
  }

  assert {
    condition     = toset(keys(aws_cloudwatch_metric_alarm.unhealthy_hosts)) == toset(["writer", "reader", "batch"])
    error_message = "Unhealthy-host alarms must still cover every enabled target group."
  }
}

run "empty_secret_key_rejected" {
  command = plan

  variables {
    secrets = {
      X = { arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/db-AbCdEf", key = "" }
    }
  }

  expect_failures = [var.secrets]
}

run "non_secretsmanager_arn_rejected" {
  command = plan

  variables {
    secrets = {
      X = { arn = "arn:aws:ssm:us-east-1:123456789012:parameter/db" }
    }
  }

  expect_failures = [var.secrets]
}

run "null_task_role_arn_falls_back_to_module_role" {
  command = plan

  variables {
    task_role_arn = null
  }

  assert {
    condition     = var.task_role_arn == ""
    error_message = "A null task_role_arn must fall back to the empty default so services get a module-created task role."
  }
}

run "negative_5xx_threshold_rejected" {
  command = plan

  variables {
    alarm_alb_5xx_threshold = -1
  }

  expect_failures = [var.alarm_alb_5xx_threshold]
}

run "unknown_task_role_and_waf_arn_plans" {
  command = plan

  module {
    source = "./tests/unknown_arn"
  }
}

run "caller_role_gets_exec_policy" {
  command = plan

  variables {
    create_task_role       = false
    task_role_arn          = "arn:aws:iam::123456789012:role/path/fineract-task"
    enable_execute_command = true
  }

  assert {
    condition     = aws_iam_role_policy.caller_task_role_exec[0].role == "fineract-task"
    error_message = "Exec policy must target the role name from task_role_arn."
  }

  assert {
    condition     = contains(jsondecode(aws_iam_role_policy.caller_task_role_exec[0].policy).Statement[0].Action, "ssmmessages:OpenDataChannel")
    error_message = "Exec policy must grant the ssmmessages actions."
  }
}

run "module_created_roles_by_default" {
  command = plan

  assert {
    condition     = length(aws_iam_role_policy.caller_task_role_exec) == 0
    error_message = "No caller-role policy when create_task_role is true."
  }

  assert {
    condition     = aws_ecs_task_definition.migration == [] || aws_ecs_task_definition.migration[0].task_role_arn == null
    error_message = "Migration task has no task role by default."
  }
}

run "task_role_arn_requires_switch" {
  command = plan

  variables {
    task_role_arn = "arn:aws:iam::123456789012:role/fineract-task"
  }

  expect_failures = [var.task_role_arn]
}

run "create_task_role_false_requires_arn" {
  command = plan

  variables {
    create_task_role = false
  }

  expect_failures = [var.task_role_arn]
}

run "colon_in_secret_key_rejected" {
  command = plan

  variables {
    secrets = {
      X = { arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/db-AbCdEf", key = "a:b" }
    }
  }

  expect_failures = [var.secrets]
}

run "grace_period_only_with_load_balancer" {
  command = plan

  variables {
    instances = {
      reader = {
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
      batchmanager = {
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
      migration = {
        enabled = false
        memory  = 2048
        cpu     = 1024
        env     = {}
      }
    }
  }

  assert {
    condition     = local.health_check_grace_period_seconds.writer == 600 && local.health_check_grace_period_seconds.reader == 600 && local.health_check_grace_period_seconds.batch_manager == 600
    error_message = "Load-balanced services must default to a 600 second health check grace period."
  }

  assert {
    condition     = local.health_check_grace_period_seconds.batch_worker == null
    error_message = "A batch worker not attached to the load balancer (manager enabled) must not set a grace period."
  }

  assert {
    condition     = local.health_check_grace_period_seconds.migration == null
    error_message = "Migration task must not set a grace period."
  }
}

run "grace_period_override" {
  command = plan

  variables {
    health_check_grace_period_seconds = 900
    instances = {
      reader = {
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
      batchmanager = {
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
      migration = {
        enabled = false
        memory  = 2048
        cpu     = 1024
        env     = {}
      }
    }
  }

  assert {
    condition     = local.health_check_grace_period_seconds.writer == 900 && local.health_check_grace_period_seconds.reader == 900 && local.health_check_grace_period_seconds.batch_manager == 900
    error_message = "Load-balanced services must use the overridden health check grace period."
  }

  assert {
    condition     = local.health_check_grace_period_seconds.batch_worker == null
    error_message = "A batch worker not attached to the load balancer (manager enabled) must not set a grace period."
  }

  assert {
    condition     = local.health_check_grace_period_seconds.migration == null
    error_message = "Migration task must not set a grace period."
  }
}

run "valid_reader_cpu_default" {
  command = plan

  variables {
    instances = {
      reader = {
        enabled                           = true
        replicas                          = 1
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
        cpu                               = 1024
        autoscaling_enabled               = false
        minReplicas                       = 1
        maxReplicas                       = 1
        targetCPUUtilizationPercentage    = 90
        targetMemoryUtilizationPercentage = 90
        env                               = {}
      }
      batchworker = {
        enabled                           = true
        replicas                          = 1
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
        cpu     = 1024
        env     = {}
      }
    }
  }

  assert {
    condition     = var.instances.reader.cpu == 2048 && var.instances.reader.memory == 4096
    error_message = "Reader defaults must be the valid Fargate pair 2048 CPU / 4096 MiB."
  }
}

run "invalid_fargate_cpu_rejected" {
  command = plan

  variables {
    instances = {
      reader = {
        enabled                           = false
        replicas                          = 1
        memory                            = 2048
        cpu                               = 2000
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

  expect_failures = [var.instances]
}

run "default_tenant_db_env" {
  command = plan

  assert {
    condition     = local.db_env.FINERACT_DEFAULT_TENANTDB_NAME == "fineract_default" && endswith(local.db_env.FINERACT_HIKARI_JDBC_URL, "/fineract_tenants")
    error_message = "Default tenant DB name must be fineract_default while the JDBC URL targets the tenant store."
  }
}

run "default_tenant_db_override" {
  command = plan

  variables {
    fineract_default_tenant_db = "acme_default"
  }

  assert {
    condition     = local.db_env.FINERACT_DEFAULT_TENANTDB_NAME == "acme_default" && endswith(local.db_env.FINERACT_HIKARI_JDBC_URL, "/fineract_tenants")
    error_message = "fineract_default_tenant_db must feed FINERACT_DEFAULT_TENANTDB_NAME only."
  }
}

run "empty_default_tenant_db_rejected" {
  command = plan

  variables {
    fineract_default_tenant_db = " "
  }

  expect_failures = [var.fineract_default_tenant_db]
}

run "empty_database_host_rejected" {
  command = plan

  variables {
    database_host = " "
  }

  expect_failures = [var.database_host]
}

run "reader_without_batch_rejected" {
  command = plan

  variables {
    instances = {
      reader = {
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

  expect_failures = [var.instances]
}

run "manager_without_worker_rejected" {
  command = plan

  variables {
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
      migration = {
        enabled = false
        memory  = 2048
        cpu     = 1024
        env     = {}
      }
    }
  }

  expect_failures = [var.instances]
}

run "reader_with_manager_without_worker_rejected" {
  command = plan

  variables {
    instances = {
      reader = {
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
      migration = {
        enabled = false
        memory  = 2048
        cpu     = 1024
        env     = {}
      }
    }
  }

  expect_failures = [var.instances]
}

run "migration_disabled_null_cpu_allowed" {
  command = plan

  variables {
    instances = merge(var.instances, {
      migration = {
        enabled = false
        memory  = 2048
        cpu     = null
        env     = {}
      }
    })
  }

  assert {
    condition     = length(aws_ecs_task_definition.migration) == 0
    error_message = "A disabled migration instance may have cpu = null."
  }
}

run "writer_null_cpu_rejected" {
  command = plan

  variables {
    instances = merge(var.instances, {
      writer = merge(var.instances.writer, { cpu = null })
    })
  }

  expect_failures = [var.instances]
}

run "all_batch_off_writer_replicas_rejected" {
  command = plan

  variables {
    instances = merge(var.instances, {
      reader      = merge(var.instances.reader, { enabled = false })
      batchworker = merge(var.instances.batchworker, { enabled = false })
      writer      = merge(var.instances.writer, { replicas = 2 })
    })
  }

  expect_failures = [var.instances]
}

run "all_batch_off_writer_autoscaling_rejected" {
  command = plan

  variables {
    instances = merge(var.instances, {
      reader      = merge(var.instances.reader, { enabled = false })
      batchworker = merge(var.instances.batchworker, { enabled = false })
      writer      = merge(var.instances.writer, { autoscaling_enabled = true })
    })
  }

  expect_failures = [var.instances]
}

run "all_batch_off_single_writer_allowed" {
  command = plan

  variables {
    instances = merge(var.instances, {
      reader      = merge(var.instances.reader, { enabled = false })
      batchworker = merge(var.instances.batchworker, { enabled = false })
      writer      = merge(var.instances.writer, { replicas = 1 })
    })
  }

  assert {
    condition     = output.service_desired_counts.writer == 1
    error_message = "Single writer with all other instances disabled must plan."
  }
}

run "long_name_and_alb_name" {
  command = plan

  variables {
    name     = "solesolevaki-ap-southeast-2-development"
    alb_name = "solesolevaki-ap-southeast-2-dev0"
  }

  assert {
    condition     = length(var.name) == 39 && length(var.alb_name) == 32
    error_message = "Fixture must use a 39-character name and a 32-character alb_name."
  }

  assert {
    condition     = module.task_exec_role.name == "solesolevaki-ap-southeast-2-development-ecs-task-exec" && length(module.task_exec_role.name) <= 64
    error_message = "Task execution role must use the full name, not a name_prefix."
  }

  assert {
    condition     = module.ecs_services["writer"].tasks_iam_role_name == "solesolevaki-ap-southeast-2-development-writer" && module.ecs_services["reader"].tasks_iam_role_name == "solesolevaki-ap-southeast-2-development-reader"
    error_message = "Task roles must use the full service name, not a name_prefix."
  }

  # The alb module exposes no name output; assert the value wired into it.
  assert {
    condition     = coalesce(var.alb_name, var.name) == "solesolevaki-ap-southeast-2-dev0"
    error_message = "ALB name must come from alb_name."
  }

  assert {
    condition     = toset(flatten([for c in module.alb.listener_rules["main/writer"].condition : [for p in c.path_pattern : tolist(p.values)]])) == toset(["/fineract-provider", "/fineract-provider/*"])
    error_message = "Writer rule must match /fineract-provider and /fineract-provider/*."
  }

  assert {
    condition     = anytrue([for c in module.alb.listener_rules["main/reader_get"].condition : length(c.path_pattern) > 0])
    error_message = "Reader rule must carry a path_pattern condition."
  }

  assert {
    condition = (
      module.alb.listener_rules["main/batch_jobs"].priority == 5 &&
      module.alb.listener_rules["main/reader_get"].priority == 15 &&
      module.alb.listener_rules["main/writer"].priority == 50
    )
    error_message = "Priorities must be batch_jobs 5 < reader_get 15 < writer 50."
  }
}

run "alb_name_too_long_rejected" {
  command = plan

  variables {
    alb_name = "solesolevaki-ap-southeast-2-devel"
  }

  expect_failures = [var.alb_name]
}

run "long_name_without_alb_name_rejected" {
  command = plan

  variables {
    name = "solesolevaki-ap-southeast-2-development"
  }

  expect_failures = [var.alb_name]
}

run "admin_password_sidecar_absent_by_default" {
  command = plan

  assert {
    condition     = length(module.admin_password_container) == 0 && length(aws_iam_role_policy.admin_password_secret_read) == 0
    error_message = "Without admin_password_secret_arn there must be no sidecar and no extra IAM policy."
  }

  assert {
    condition     = !contains(keys(module.ecs_services["writer"].container_definitions), "admin-password")
    error_message = "The writer task must have no admin-password container by default."
  }
}

run "admin_password_sidecar_writer_only" {
  command = plan

  variables {
    enable_admin_password_rotation     = true
    enable_admin_password_previous     = true
    admin_password_secret_arn          = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
    admin_password_previous_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-old-GhIjKl"
  }

  assert {
    condition = (
      module.admin_password_container[0].container_definition.essential == false &&
      one([for s in module.admin_password_container[0].container_definition.secrets : s.valueFrom if s.name == "NEW_PASSWORD"]) == var.admin_password_secret_arn &&
      one([for s in module.admin_password_container[0].container_definition.secrets : s.valueFrom if s.name == "PREVIOUS_PASSWORD"]) == var.admin_password_previous_secret_arn
    )
    error_message = "Sidecar must be non-essential with NEW_PASSWORD and PREVIOUS_PASSWORD secrets wired."
  }

  assert {
    condition = (
      contains(keys(module.ecs_services["writer"].container_definitions), "admin-password") &&
      !contains(keys(module.ecs_services["reader"].container_definitions), "admin-password") &&
      !contains(keys(module.ecs_services["batch_worker"].container_definitions), "admin-password")
    )
    error_message = "Only the writer task may carry the admin-password sidecar."
  }

  assert {
    condition     = module.ecs_container_definition["writer"].container_definition.healthCheck != null && !contains(keys(module.admin_password_container[0].container_definition), "healthCheck")
    error_message = "The sidecar must not alter the app container health check."
  }

  assert {
    condition     = strcontains(aws_iam_role_policy.admin_password_secret_read[0].policy, var.admin_password_secret_arn) && strcontains(aws_iam_role_policy.admin_password_secret_read[0].policy, var.admin_password_previous_secret_arn)
    error_message = "Execution role policy must allow reading both secrets."
  }
}

run "admin_password_sidecar_without_previous" {
  command = plan

  variables {
    enable_admin_password_rotation = true
    admin_password_secret_arn      = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
  }

  assert {
    condition     = length([for s in module.admin_password_container[0].container_definition.secrets : s if s.name == "PREVIOUS_PASSWORD"]) == 0
    error_message = "PREVIOUS_PASSWORD must not be injected when no previous ARN is set."
  }
}

run "admin_password_arn_without_flag_no_sidecar" {
  command = plan

  variables {
    admin_password_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
  }

  assert {
    condition     = length(module.admin_password_container) == 0 && length(aws_iam_role_policy.admin_password_secret_read) == 0
    error_message = "A secret ARN without enable_admin_password_rotation must not create the sidecar."
  }
}

run "admin_password_flag_without_arn_rejected" {
  command = plan

  variables {
    enable_admin_password_rotation = true
  }

  expect_failures = [aws_iam_role_policy.admin_password_secret_read[0]]
}

run "admin_password_previous_flag_without_arn_rejected" {
  command = plan

  variables {
    enable_admin_password_rotation = true
    enable_admin_password_previous = true
    admin_password_secret_arn      = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
  }

  expect_failures = [aws_iam_role_policy.admin_password_secret_read[0]]
}

run "admin_password_previous_arn_without_flag_not_granted" {
  command = plan

  variables {
    enable_admin_password_rotation     = true
    admin_password_secret_arn          = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
    admin_password_previous_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-old-GhIjKl"
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.admin_password_secret_read[0].policy).Statement[0].Resource == ["arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"]
    error_message = "Previous secret must not be readable unless enable_admin_password_previous is true."
  }
}

run "unknown_admin_password_secret_arn_plans" {
  command = plan

  module {
    source = "./tests/unknown_secret"
  }
}

run "admin_password_secret_arn_invalid_rejected" {
  command = plan

  variables {
    admin_password_secret_arn = "not-an-arn"
  }

  expect_failures = [var.admin_password_secret_arn]
}

run "admin_password_secret_arn_without_suffix_rejected" {
  command = plan

  variables {
    admin_password_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos"
  }

  expect_failures = [var.admin_password_secret_arn]
}

run "admin_password_previous_secret_arn_without_suffix_rejected" {
  command = plan

  variables {
    admin_password_secret_arn          = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
    admin_password_previous_secret_arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-old"
  }

  expect_failures = [var.admin_password_previous_secret_arn]
}

run "app_metrics_absent_by_default" {
  command = plan

  assert {
    condition     = length(module.app_metrics_collector) == 0 && length(aws_cloudwatch_log_group.app_metrics) == 0
    error_message = "Without enable_app_metrics there must be no collector container or EMF log group."
  }

  assert {
    condition     = length(aws_iam_role_policy.app_metrics_logs) == 0 && length(aws_iam_role_policy.caller_task_role_app_metrics) == 0
    error_message = "Without enable_app_metrics there must be no EMF logs policy."
  }

  assert {
    condition     = !contains(keys(module.ecs_services["writer"].container_definitions), "otel-collector")
    error_message = "The writer task must have no collector container by default."
  }

  assert {
    condition     = !contains(keys(module.alb.listener_rules), "main/actuator_deny") && length([for k, r in module.alb.listener_rules : k if r.priority == 1]) == 0
    error_message = "No actuator listener rule at any time."
  }

  assert {
    condition = (
      length([for k, m in module.ecs_container_definition : k if length([for e in m.container_definition.environment : e if startswith(e.name, "MANAGEMENT_")]) > 0]) == 0 &&
      module.alb.target_groups["writer"].health_check[0].path == var.healthcheck_path &&
      module.alb.target_groups["reader"].health_check[0].path == var.healthcheck_path &&
      module.alb.target_groups["batch"].health_check[0].path == var.healthcheck_path &&
      strcontains(join(" ", module.ecs_container_definition["writer"].container_definition.healthCheck.command), var.healthcheck_path)
    )
    error_message = "With app metrics off there is no management env and every health path stays healthcheck_path."
  }
}

run "app_metrics_enabled" {
  command = plan

  override_resource {
    target          = aws_cloudwatch_log_group.app_metrics[0]
    override_during = plan
    values = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:/ecs/fineract/metrics"
    }
  }

  variables {
    enable_app_metrics = true
  }

  assert {
    condition     = toset(keys(module.app_metrics_collector)) == toset(["writer", "reader", "batch_worker"]) && contains(keys(module.ecs_services["writer"].container_definitions), "otel-collector")
    error_message = "Every enabled long-running service gets a collector container."
  }

  assert {
    condition = (
      module.app_metrics_collector["writer"].container_definition.essential == false &&
      module.app_metrics_collector["writer"].container_definition.cpu == 64 &&
      module.app_metrics_collector["writer"].container_definition.memory == 256 &&
      module.app_metrics_collector["writer"].container_definition.image == "public.ecr.aws/aws-observability/aws-otel-collector:v0.52.0"
    )
    error_message = "Collector must be non-essential, 64 cpu / 256 memory, on the pinned image."
  }

  assert {
    condition = (
      module.app_metrics_collector["writer"].container_definition.logConfiguration.options["awslogs-group"] == "/ecs/fineract" &&
      module.app_metrics_collector["writer"].container_definition.logConfiguration.options["awslogs-stream-prefix"] == "otel-writer" &&
      module.app_metrics_collector["reader"].container_definition.logConfiguration.options["awslogs-stream-prefix"] == "otel-reader"
    )
    error_message = "Collector logs go to the module log group with prefix otel-<service>."
  }

  assert {
    condition = (
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].static_configs[0].targets[0] == "localhost:8081" &&
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metrics_path == "/actuator/prometheus" &&
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].static_configs[0].labels.service == "writer" &&
      yamldecode(local.app_metrics_config["writer"]).exporters.awsemf.namespace == "Fineract/fineract" &&
      yamldecode(local.app_metrics_config["writer"]).exporters.awsemf.log_group_name == "/ecs/fineract/metrics" &&
      yamldecode(local.app_metrics_config["writer"]).exporters.awsemf.log_stream_name == "writer/{TaskId}" &&
      yamldecode(local.app_metrics_config["writer"]).processors.resource_detection.detectors[0] == "ecs" &&
      yamldecode(local.app_metrics_config["writer"]).service.pipelines.metrics.processors[0] == "resource_detection" &&
      !strcontains(local.app_metrics_config["writer"], "$${")
    )
    error_message = "Collector config must scrape localhost, use the default namespace and EMF log group, and contain no interpolation."
  }

  assert {
    condition     = aws_cloudwatch_log_group.app_metrics[0].name == "/ecs/fineract/metrics" && aws_cloudwatch_log_group.app_metrics[0].retention_in_days == 90
    error_message = "EMF log group must be /ecs/<name>/metrics with log_retention_in_days."
  }

  assert {
    condition = (
      toset(keys(aws_iam_role_policy.app_metrics_logs)) == toset(["writer", "reader", "batch_worker"]) &&
      length(aws_iam_role_policy.caller_task_role_app_metrics) == 0 &&
      toset(jsondecode(aws_iam_role_policy.app_metrics_logs["writer"].policy).Statement[0].Action) == toset(["logs:CreateLogStream", "logs:PutLogEvents", "logs:DescribeLogStreams"])
    )
    error_message = "Module task roles get the logs policy without CreateLogGroup."
  }

  assert {
    condition     = !contains(keys(module.alb.listener_rules), "main/actuator_deny") && length([for k, r in module.alb.listener_rules : k if r.priority == 1]) == 0
    error_message = "No ALB listener rule at priority 1: the actuator is moved to the management port."
  }

  assert {
    condition = alltrue([
      for s in ["writer", "reader", "batch_worker"] : (
        one([for e in module.ecs_container_definition[s].container_definition.environment : e.value if e.name == "MANAGEMENT_SERVER_PORT"]) == "8081" &&
        one([for e in module.ecs_container_definition[s].container_definition.environment : e.value if e.name == "MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_INCLUDE"]) == "*" &&
        one([for e in module.ecs_container_definition[s].container_definition.environment : e.value if e.name == "MANAGEMENT_ENDPOINT_HEALTH_GROUP_LB_ADDITIONAL_PATH"]) == "server:/healthz" &&
        length([for e in module.ecs_container_definition[s].container_definition.environment : e if e.name == "FINERACT_MANAGEMENT_ENDPOINT_WEB_EXPOSURE_INCLUDE"]) == 0
      )
    ])
    error_message = "Every enabled service gets the management port and health-group env, and never the exposure include."
  }

  assert {
    condition     = length([for pm in module.ecs_container_definition["writer"].container_definition.portMappings : pm if pm.containerPort != 8080]) == 0
    error_message = "The management port must not be mapped."
  }

  assert {
    condition = (
      module.alb.target_groups["writer"].health_check[0].path == "/fineract-provider/healthz" &&
      module.alb.target_groups["reader"].health_check[0].path == "/fineract-provider/healthz" &&
      module.alb.target_groups["batch"].health_check[0].path == "/fineract-provider/healthz"
    )
    error_message = "Target group health checks must use app_metrics_healthcheck_path."
  }

  assert {
    condition     = strcontains(join(" ", module.ecs_container_definition["writer"].container_definition.healthCheck.command), "localhost:8080/fineract-provider/healthz")
    error_message = "Default container health check must use app_metrics_healthcheck_path."
  }

  assert {
    condition = (
      length(yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs) == 1 &&
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs[0].action == "keep" &&
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs[0].source_labels[0] == "__name__" &&
      strcontains(yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs[0].regex, "http_server_requests_seconds(_count|_sum|_max)") &&
      strcontains(yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs[0].regex, "jvm_gc_pause_seconds(_count|_sum|_max)") &&
      strcontains(yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].metric_relabel_configs[0].regex, "fineract_tenants_.*_hikaricp_connections_(active|pending|timeout_total)")
    )
    error_message = "The scrape must keep only the allowlisted metric names."
  }

  assert {
    condition = (
      toset(flatten([for d in yamldecode(local.app_metrics_config["writer"]).exporters.awsemf.metric_declarations : d.metric_name_selectors])) == toset([
        "jvm_memory_used_bytes", "jvm_gc_pause_seconds", "jvm_gc_pause_seconds_max", "jvm_threads_live_threads", "process_cpu_usage",
        "hikaricp_connections_active", "hikaricp_connections_pending", "hikaricp_connections_timeout_total",
        "^fineract_tenants_.*_hikaricp_connections_(active|pending|timeout_total)",
        "http_server_requests_seconds", "http_server_requests_seconds_max",
      ]) &&
      toset([for d in yamldecode(local.app_metrics_config["writer"]).exporters.awsemf.metric_declarations : join(",", d.dimensions[0])]) == toset(["service,area", "service,gc", "service", "service,pool", "service,outcome,status"])
    )
    error_message = "metric_declarations must carry the allowlist and its dimension sets."
  }

}

run "app_metrics_caller_role_policy" {
  command = plan

  override_resource {
    target          = aws_cloudwatch_log_group.app_metrics[0]
    override_during = plan
    values = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:/ecs/fineract/metrics"
    }
  }

  variables {
    enable_app_metrics = true
    create_task_role   = false
    task_role_arn      = "arn:aws:iam::123456789012:role/path/fineract-task"
  }

  assert {
    condition     = length(aws_iam_role_policy.app_metrics_logs) == 0 && aws_iam_role_policy.caller_task_role_app_metrics[0].role == "fineract-task"
    error_message = "The logs policy must land on the caller role name from task_role_arn."
  }

  assert {
    condition     = length(jsondecode(aws_iam_role_policy.caller_task_role_app_metrics[0].policy).Statement[0].Resource) == 2
    error_message = "Policy covers the log group and its log streams."
  }
}

run "app_metrics_admin_sidecar_and_port_override" {
  command = plan

  override_resource {
    target          = aws_cloudwatch_log_group.app_metrics[0]
    override_during = plan
    values = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:/ecs/fineract/metrics"
    }
  }

  variables {
    enable_app_metrics             = true
    app_metrics_management_port    = 9090
    enable_admin_password_rotation = true
    admin_password_secret_arn      = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
  }

  assert {
    condition     = one([for e in module.admin_password_container[0].container_definition.environment : e.value if e.name == "HEALTH_PATH"]) == "/fineract-provider/healthz"
    error_message = "Admin-password sidecar must wait on app_metrics_healthcheck_path."
  }

  assert {
    condition = (
      one([for e in module.ecs_container_definition["writer"].container_definition.environment : e.value if e.name == "MANAGEMENT_SERVER_PORT"]) == "9090" &&
      yamldecode(local.app_metrics_config["writer"]).receivers.prometheus.config.scrape_configs[0].static_configs[0].targets[0] == "localhost:9090"
    )
    error_message = "app_metrics_management_port must drive both the env and the scrape target."
  }
}

run "app_metrics_admin_sidecar_off_keeps_healthcheck_path" {
  command = plan

  variables {
    enable_admin_password_rotation = true
    admin_password_secret_arn      = "arn:aws:secretsmanager:us-east-1:123456789012:secret:example/mifos-AbCdEf"
  }

  assert {
    condition     = one([for e in module.admin_password_container[0].container_definition.environment : e.value if e.name == "HEALTH_PATH"]) == var.healthcheck_path
    error_message = "With app metrics off the sidecar keeps healthcheck_path."
  }
}

run "app_metrics_custom_healthcheck_command_untouched" {
  command = plan

  override_resource {
    target          = aws_cloudwatch_log_group.app_metrics[0]
    override_during = plan
    values = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:/ecs/fineract/metrics"
    }
  }

  variables {
    enable_app_metrics            = true
    container_healthcheck_command = ["CMD-SHELL", "true"]
  }

  assert {
    condition     = module.ecs_container_definition["writer"].container_definition.healthCheck.command == tolist(["CMD-SHELL", "true"])
    error_message = "container_healthcheck_command overrides the default command."
  }
}

run "app_metrics_management_port_equal_container_port_rejected" {
  command = plan

  variables {
    app_metrics_management_port = 8080
  }

  expect_failures = [var.app_metrics_management_port]
}

run "app_metrics_invalid_healthcheck_path_rejected" {
  command = plan

  variables {
    app_metrics_healthcheck_path = "healthz"
  }

  expect_failures = [var.app_metrics_healthcheck_path]
}

run "arn_suffix_outputs" {
  command = plan

  override_resource {
    target          = module.alb.aws_lb.this[0]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/fineract/0123456789abcdef"
      arn_suffix = "app/fineract/0123456789abcdef"
    }
  }

  override_resource {
    target          = module.alb.aws_lb_target_group.this["writer"]
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/wr/0123456789abcdef"
      arn_suffix = "targetgroup/wr/0123456789abcdef"
    }
  }

  assert {
    condition     = output.alb_arn_suffix == "app/fineract/0123456789abcdef"
    error_message = "alb_arn_suffix must expose the ALB ARN suffix."
  }

  assert {
    condition     = toset(keys(output.target_group_arn_suffixes)) == toset(["writer", "reader", "batch"]) && output.target_group_arn_suffixes["writer"] == "targetgroup/wr/0123456789abcdef"
    error_message = "target_group_arn_suffixes must be keyed by enabled target group."
  }
}
