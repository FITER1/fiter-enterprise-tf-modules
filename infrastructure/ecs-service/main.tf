/**
 * # ecs-service
 *
 * A generic ECS Fargate service attached to an existing ALB listener (for example the `alb_listener_arn` of `fineract-ecs`) through a path-scoped listener rule. Bring-your-own cluster, VPC, subnets and ALB.
 *
 * `name` is used verbatim for IAM roles (no `name_prefix`), so keep it within the 64-character IAM role limit. `listener_rule_priority` must be above 50 because `fineract-ecs` reserves 1, 5, 15 and 50.
 */

resource "aws_cloudwatch_log_group" "this" {
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_in_days
  tags              = var.tags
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

  policies = {
    AmazonECSTaskExecutionRolePolicy = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
  }

  tags = var.tags
}

resource "aws_iam_role_policy" "secrets" {
  count = length(var.secrets) > 0 ? 1 : 0

  name = "${var.name}-secrets"
  role = module.task_exec_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = distinct([for s in var.secrets : s.arn])
    }]
  })
}

resource "aws_lb_target_group" "this" {
  name_prefix = "ecs-"
  vpc_id      = var.vpc_id
  port        = var.container_port
  protocol    = "HTTP"
  target_type = "ip"

  health_check {
    enabled             = true
    path                = var.health_check_path
    matcher             = "200-399"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = var.tags
}

resource "aws_lb_listener_rule" "this" {
  listener_arn = var.alb_listener_arn
  priority     = var.listener_rule_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }

  condition {
    path_pattern {
      values = var.path_patterns
    }
  }

  dynamic "condition" {
    for_each = length(var.host_headers) > 0 ? [1] : []

    content {
      host_header {
        values = var.host_headers
      }
    }
  }

  tags = var.tags
}

resource "aws_security_group" "tasks" {
  name        = "${var.name}-tasks"
  description = "Task security group for ${var.name}"
  vpc_id      = var.vpc_id
  tags        = var.tags
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  security_group_id            = aws_security_group.tasks.id
  referenced_security_group_id = var.alb_security_group_id
  from_port                    = var.container_port
  to_port                      = var.container_port
  ip_protocol                  = "tcp"
  description                  = "Allow ALB traffic"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.tasks.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

module "service" {
  source  = "terraform-aws-modules/ecs/aws//modules/service"
  version = "6.9.0"

  name        = var.name
  cluster_arn = var.cluster_arn

  launch_type   = "FARGATE"
  cpu           = var.cpu
  memory        = var.memory
  desired_count = var.autoscaling_min_capacity

  autoscaling_min_capacity = var.autoscaling_min_capacity
  autoscaling_max_capacity = var.autoscaling_max_capacity

  subnet_ids       = var.subnet_ids
  assign_public_ip = var.assign_public_ip

  create_security_group = false
  security_group_ids    = [aws_security_group.tasks.id]

  create_task_exec_iam_role = false
  task_exec_iam_role_arn    = module.task_exec_role.arn

  create_tasks_iam_role          = true
  tasks_iam_role_name            = var.name
  tasks_iam_role_use_name_prefix = false

  load_balancer = {
    default = {
      target_group_arn = aws_lb_listener_rule.this.action[0].target_group_arn
      container_name   = var.name
      container_port   = var.container_port
    }
  }

  container_definitions = {
    "${var.name}" = merge(module.container_definition.container_definition, {
      create_cloudwatch_log_group = false # the service submodule would otherwise create its own group
    })
  }

  tags = var.tags
}

module "container_definition" {
  source  = "terraform-aws-modules/ecs/aws//modules/container-definition"
  version = "6.9.0"

  name  = var.name
  image = var.image

  create_cloudwatch_log_group = false

  portMappings = [
    {
      name          = "http"
      containerPort = var.container_port
      hostPort      = var.container_port
      protocol      = "tcp"
    }
  ]

  environment = [for key, value in var.environment : { name = key, value = value }]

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
      awslogs-group         = aws_cloudwatch_log_group.this.name
      awslogs-region        = var.aws_region
      awslogs-stream-prefix = var.name
    }
  }
}
