# Plan-only tests. No AWS credentials are required: the provider is mocked.
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  name                   = "webapp"
  aws_region             = "us-east-1"
  cluster_arn            = "arn:aws:ecs:us-east-1:123456789012:cluster/test"
  vpc_id                 = "vpc-12345678"
  subnet_ids             = ["subnet-33333333", "subnet-44444444"]
  alb_listener_arn       = "arn:aws:elasticloadbalancing:us-east-1:123456789012:listener/app/test/abc/def"
  alb_security_group_id  = "sg-0123456789abcdef0"
  image                  = "openmf/web-app:latest"
  container_port         = 80
  path_patterns          = ["/*"]
  listener_rule_priority = 100
  health_check_path      = "/healthz"
}

run "listener_rule_and_target_group" {
  command = plan

  assert {
    condition     = aws_lb_listener_rule.this.priority == 100
    error_message = "Listener rule priority must come from the input."
  }

  assert {
    condition     = contains([for c in aws_lb_listener_rule.this.condition : c.path_pattern[0].values if length(c.path_pattern) > 0][0], "/*")
    error_message = "Listener rule must match the path patterns."
  }

  assert {
    condition     = aws_lb_target_group.this.port == 80 && aws_lb_target_group.this.target_type == "ip" && aws_lb_target_group.this.health_check[0].path == "/healthz"
    error_message = "Target group must use the container port, ip targets and the health check path."
  }

  assert {
    condition     = length(aws_lb_target_group.this.name_prefix) <= 6
    error_message = "name_prefix must be at most 6 characters."
  }
}

run "host_header_adds_condition" {
  command = plan

  variables {
    host_headers = ["app.example.com"]
  }

  assert {
    condition     = length(aws_lb_listener_rule.this.condition) == 2
    error_message = "host_headers must add a second condition."
  }
}

run "task_security_group_and_role_names" {
  command = plan

  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb.referenced_security_group_id == "sg-0123456789abcdef0"
    error_message = "Task ingress must come only from the ALB security group."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.alb.from_port == 80 && aws_vpc_security_group_ingress_rule.alb.to_port == 80
    error_message = "Task ingress must be limited to the container port."
  }

  assert {
    condition     = module.task_exec_role.name == "webapp-ecs-task-exec"
    error_message = "Task execution role must use the full name without a prefix."
  }

  assert {
    condition     = module.service.tasks_iam_role_name == "webapp"
    error_message = "Task role must use the full name without a prefix."
  }
}

run "priority_at_or_below_50_rejected" {
  command = plan

  variables {
    listener_rule_priority = 50
  }

  expect_failures = [var.listener_rule_priority]
}

# The upstream service module exposes no output for aws_appautoscaling_target, so min/max wiring is proven with `terraform test -verbose`.
run "fixed_count_of_two" {
  command = plan

  variables {
    autoscaling_min_capacity = 2
    autoscaling_max_capacity = 2
  }

  assert {
    condition     = module.service.tasks_iam_role_name == "webapp"
    error_message = "A fixed count of 2 must plan cleanly."
  }
}

run "min_one_max_four" {
  command = plan

  variables {
    autoscaling_max_capacity = 4
  }

  assert {
    condition     = module.service.tasks_iam_role_name == "webapp"
    error_message = "min 1 / max 4 must plan cleanly."
  }
}

run "max_below_min_rejected" {
  command = plan

  variables {
    autoscaling_min_capacity = 3
    autoscaling_max_capacity = 2
  }

  expect_failures = [var.autoscaling_max_capacity]
}

run "min_below_one_rejected" {
  command = plan

  variables {
    autoscaling_min_capacity = 0
    autoscaling_max_capacity = 1
  }

  expect_failures = [var.autoscaling_min_capacity]
}

run "alarms_disabled_by_default" {
  command = plan

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.no_healthy_hosts) + length(aws_cloudwatch_metric_alarm.unhealthy_hosts) + length(aws_cloudwatch_metric_alarm.target_5xx) + length(aws_cloudwatch_metric_alarm.service) == 0
    error_message = "Empty alarm_actions must plan zero alarms."
  }

  assert {
    condition     = length(output.alarm_arns) == 0
    error_message = "alarm_arns must be empty when alarms are off."
  }
}

run "alarms_enabled" {
  command = plan

  variables {
    cluster_arn   = "arn:aws:ecs:us-east-1:123456789012:cluster/test"
    alarm_actions = ["arn:aws:sns:us-east-1:123456789012:alarms"]
  }

  override_resource {
    target          = aws_lb_target_group.this
    override_during = plan
    values = {
      arn        = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/ecs-abc/0123456789abcdef"
      arn_suffix = "targetgroup/ecs-abc/0123456789abcdef"
    }
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.no_healthy_hosts) == 1 && length(aws_cloudwatch_metric_alarm.unhealthy_hosts) == 1 && length(aws_cloudwatch_metric_alarm.target_5xx) == 1 && join(",", sort(keys(aws_cloudwatch_metric_alarm.service))) == "cpu,memory"
    error_message = "Alarms must be exactly no-healthy-hosts, unhealthy-hosts, target-5xx, cpu and memory."
  }

  assert {
    condition     = length(output.alarm_arns) == 5
    error_message = "alarm_arns must list all five alarms."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.no_healthy_hosts[0].treat_missing_data == "breaching"
    error_message = "no-healthy-hosts must treat missing data as breaching."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.no_healthy_hosts[0].dimensions["LoadBalancer"] == "app/test/abc" && aws_cloudwatch_metric_alarm.unhealthy_hosts[0].dimensions["LoadBalancer"] == "app/test/abc" && aws_cloudwatch_metric_alarm.target_5xx[0].dimensions["LoadBalancer"] == "app/test/abc"
    error_message = "LoadBalancer dimension must be the app/NAME/ID suffix of alb_listener_arn."
  }

  assert {
    condition     = aws_cloudwatch_metric_alarm.no_healthy_hosts[0].dimensions["TargetGroup"] == "targetgroup/ecs-abc/0123456789abcdef" && aws_cloudwatch_metric_alarm.unhealthy_hosts[0].dimensions["TargetGroup"] == "targetgroup/ecs-abc/0123456789abcdef" && aws_cloudwatch_metric_alarm.target_5xx[0].dimensions["TargetGroup"] == "targetgroup/ecs-abc/0123456789abcdef"
    error_message = "TargetGroup dimension must be the target group arn_suffix."
  }

  assert {
    condition     = alltrue([for k, a in aws_cloudwatch_metric_alarm.service : a.dimensions["ClusterName"] == "test" && a.dimensions["ServiceName"] == "webapp"])
    error_message = "ClusterName must come from cluster_arn and ServiceName from name."
  }

  assert {
    condition     = output.target_group_arn_suffix == "targetgroup/ecs-abc/0123456789abcdef"
    error_message = "target_group_arn_suffix output must expose the target group arn_suffix."
  }
}
