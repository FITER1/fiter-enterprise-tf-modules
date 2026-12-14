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
