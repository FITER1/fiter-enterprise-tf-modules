mock_provider "aws" {
  mock_resource "aws_secretsmanager_secret" {
    defaults = {
      arn = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test-AbCdEf"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
}

variables {
  clustername = "test"
}

run "random_only" {
  command = plan
  variables {
    secrets = {
      "a" = {}
      "b" = { passwordLength = 20 }
    }
  }
  assert {
    condition     = length(random_string.strong_upper_digit) == 0 && length(random_string.strong_lower_special) == 0
    error_message = "random entries must not create random_string"
  }
  assert {
    condition     = alltrue([for k, m in module.secrets_manager : nonsensitive(m.secret_string) == null])
    error_message = "random entries keep the write-only generated password (no secret_string)"
  }
}

run "strong" {
  command = apply
  variables {
    secrets = {
      "a" = {}
      "s" = { policy = "strong", passwordLength = 25, generation = 3 }
    }
  }
  assert {
    condition     = length(random_string.strong_upper_digit) == 1 && length(random_string.strong_lower_special) == 1
    error_message = "one strong entry creates two random_strings"
  }
  assert {
    condition     = random_string.strong_upper_digit["s"].keepers.generation == "3" && random_string.strong_lower_special["s"].keepers.generation == "3"
    error_message = "generation keeper"
  }
  assert {
    condition     = nonsensitive(module.secrets_manager["s"].secret_string) != null && nonsensitive(module.secrets_manager["a"].secret_string) == null
    error_message = "strong entry sets secret_string (create_random_password false); random entry does not"
  }
  assert {
    condition = (
      length(regexall("[a-z]", nonsensitive(module.secrets_manager["s"].secret_string))) >= 1 &&
      length(regexall("[A-Z]", nonsensitive(module.secrets_manager["s"].secret_string))) >= 1 &&
      length(regexall("[0-9]", nonsensitive(module.secrets_manager["s"].secret_string))) >= 1 &&
      length(regexall("[!#%*+=?@^-]", nonsensitive(module.secrets_manager["s"].secret_string))) >= 1
    )
    error_message = "strong classes present"
  }
  assert {
    condition     = length(nonsensitive(module.secrets_manager["s"].secret_string)) == 25
    error_message = "interleaved length"
  }
  assert {
    condition     = random_string.strong_upper_digit["s"].length == 13 && random_string.strong_lower_special["s"].length == 12
    error_message = "lengths split to total passwordLength"
  }
}

run "strong_too_short" {
  command = plan
  variables {
    secrets = { "s" = { policy = "strong", passwordLength = 10 } }
  }
  expect_failures = [var.secrets]
}

run "unknown_policy" {
  command = plan
  variables {
    secrets = { "s" = { policy = "foo" } }
  }
  expect_failures = [var.secrets]
}
