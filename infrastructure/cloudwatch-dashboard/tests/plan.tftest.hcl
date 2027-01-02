# Plan-only tests. No AWS credentials are required: the provider is mocked.
mock_provider "aws" {}

variables {
  name                  = "fineract"
  aws_region            = "us-east-1"
  alb_arn_suffix        = "app/fineract/0123456789abcdef"
  cluster_name          = "fineract"
  db_cluster_identifier = "fineract-aurora"

  services = {
    writer = {
      service_name            = "fineract-writer"
      target_group_arn_suffix = "targetgroup/fineract-writer/0123456789abcdef"
    }
  }
}

run "minimal_rows" {
  command = plan

  assert {
    condition     = can(jsondecode(aws_cloudwatch_dashboard.this.dashboard_body))
    error_message = "dashboard_body must be valid JSON."
  }

  assert {
    condition = alltrue([
      for h in ["## ALB", "## Service: writer", "## Aurora", "## Alarm status"] :
      contains([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.markdown if w.type == "text"], h)
    ])
    error_message = "ALB, service, Aurora and alarm status rows must be present."
  }

  assert {
    condition = alltrue([
      for h in ["## Webapp", "## JVM and Hikari"] :
      !contains([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.markdown if w.type == "text"], h)
    ])
    error_message = "Webapp and JVM rows must be absent by default."
  }

  assert {
    condition     = length([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w if w.type == "alarm"]) == 0
    error_message = "An empty alarm_arns must render a text placeholder, not an alarm widget."
  }

  assert {
    condition     = output.dashboard_name == "fineract"
    error_message = "dashboard_name must be the name input."
  }
}

run "webapp_row" {
  command = plan

  variables {
    webapp = {
      service_name            = "webapp"
      target_group_arn_suffix = "targetgroup/webapp/0123456789abcdef"
    }
  }

  assert {
    condition     = contains([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.markdown if w.type == "text"], "## Webapp")
    error_message = "Webapp row must be present when webapp is set."
  }
}

run "jvm_row_and_alarms" {
  command = plan

  variables {
    app_metrics_namespace = "Fineract/fineract"
    alarm_arns            = ["arn:aws:cloudwatch:us-east-1:123456789012:alarm:a", "arn:aws:cloudwatch:us-east-1:123456789012:alarm:b"]
  }

  assert {
    condition     = contains([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.markdown if w.type == "text"], "## JVM and Hikari")
    error_message = "JVM row must be present when app_metrics_namespace is set."
  }

  assert {
    condition     = tolist([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.alarms if w.type == "alarm"][0]) == var.alarm_arns
    error_message = "The alarm widget must list the given ARNs."
  }
}

run "service_without_target_group" {
  command = plan

  variables {
    services = {
      writer = {
        service_name            = "fineract-writer"
        target_group_arn_suffix = "targetgroup/fineract-writer/0123456789abcdef"
      }
      batch_worker = {
        service_name = "fineract-batch_worker"
      }
    }
    webapp = {
      service_name = "webapp"
    }
  }

  assert {
    condition     = can(jsondecode(aws_cloudwatch_dashboard.this.dashboard_body))
    error_message = "dashboard_body must be valid JSON."
  }

  assert {
    condition = alltrue([
      for h in ["## Service: writer", "## Service: batch_worker", "## Webapp"] :
      contains([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w.properties.markdown if w.type == "text"], h)
    ])
    error_message = "Services without a target group still get their row."
  }

  assert {
    condition = (
      length([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w if w.type == "metric" && strcontains(w.properties.title, "healthy and unhealthy hosts")]) == 1 &&
      length([for w in jsondecode(aws_cloudwatch_dashboard.this.dashboard_body).widgets : w if w.type == "metric" && strcontains(w.properties.title, "fineract-batch_worker")]) == 2
    )
    error_message = "Only the service with a target group gets the healthy hosts widget."
  }
}
