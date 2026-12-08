mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }
  # INFO: The nested `iam-role` module merges the policy documents with
  # `source_policy_documents`, which only accepts a valid JSON.
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  # INFO: The ARN of the default execution role is known during plan, so that the actions can
  # be compared with it.
  mock_resource "aws_iam_role" {
    override_during = plan
    defaults = {
      arn = "arn:aws:iam::123456789012:role/budget-budget-test-execution"
    }
  }
}

mock_provider "telemetry" {}

variables {
  name = "budget-test"
  limit = {
    amount = 100
  }
  actions = [
    {
      name      = "deny-ec2"
      type      = "APPLY_IAM_POLICY"
      threshold = 100
      iam = {
        policy = "arn:aws:iam::123456789012:policy/deny-ec2"
        groups = ["developers"]
      }
      emails = ["finops@example.com"]
    },
    {
      name      = "stop-ec2"
      type      = "RUN_SSM_DOCUMENTS"
      approval  = "AUTOMATIC"
      threshold = 120
      ssm = {
        action    = "STOP_EC2_INSTANCES"
        region    = "us-east-1"
        instances = ["i-0123456789abcdef0"]
      }
      sns_topic = "arn:aws:sns:us-east-1:123456789012:budget-alerts"
    },
  ]
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "no_actions" {
  command = plan
  variables {
    actions = []
  }
  assert {
    condition = alltrue([
      length(module.execution_role) == 0,
      length(data.aws_caller_identity.this) == 0,
      length(aws_budgets_budget_action.this) == 0,
    ])
    error_message = "The default execution role must not be created without actions."
  }
  assert {
    condition     = output.execution_role == null
    error_message = "`execution_role` output must be `null` without actions."
  }
}

run "default_execution_role" {
  command = plan
  assert {
    condition     = length(module.execution_role) == 1 && module.execution_role[0].name == "budget-budget-test-execution"
    error_message = "The default execution role must be created with the name `budget-$${var.name}-execution` when actions exist."
  }
  assert {
    condition = length(aws_budgets_budget_action.this) == 2 && alltrue([
      for action in aws_budgets_budget_action.this :
      action.execution_role_arn == "arn:aws:iam::123456789012:role/budget-budget-test-execution"
    ])
    error_message = "All actions must use the default execution role."
  }
  assert {
    condition     = output.execution_role.arn == "arn:aws:iam::123456789012:role/budget-budget-test-execution" && output.execution_role.name == "budget-budget-test-execution"
    error_message = "`execution_role` output must expose the ARN and the name of the default execution role."
  }
}

run "action_definitions" {
  command = plan
  assert {
    condition = alltrue([
      aws_budgets_budget_action.this["deny-ec2"].action_type == "APPLY_IAM_POLICY",
      aws_budgets_budget_action.this["deny-ec2"].approval_model == "MANUAL",
      aws_budgets_budget_action.this["deny-ec2"].definition[0].iam_action_definition[0].policy_arn == "arn:aws:iam::123456789012:policy/deny-ec2",
      toset(aws_budgets_budget_action.this["deny-ec2"].definition[0].iam_action_definition[0].groups) == toset(["developers"]),
      aws_budgets_budget_action.this["deny-ec2"].definition[0].iam_action_definition[0].roles == null,
      length(aws_budgets_budget_action.this["deny-ec2"].definition[0].ssm_action_definition) == 0,
      one(aws_budgets_budget_action.this["deny-ec2"].subscriber).subscription_type == "EMAIL",
    ])
    error_message = "An `APPLY_IAM_POLICY` action must render only `iam_action_definition`, omit empty principals and notify `emails`."
  }
  assert {
    condition = alltrue([
      aws_budgets_budget_action.this["stop-ec2"].approval_model == "AUTOMATIC",
      aws_budgets_budget_action.this["stop-ec2"].definition[0].ssm_action_definition[0].action_sub_type == "STOP_EC2_INSTANCES",
      length(aws_budgets_budget_action.this["stop-ec2"].definition[0].iam_action_definition) == 0,
      one(aws_budgets_budget_action.this["stop-ec2"].subscriber).subscription_type == "SNS",
    ])
    error_message = "A `RUN_SSM_DOCUMENTS` action must render only `ssm_action_definition` and notify `sns_topic`."
  }
}

run "execution_role_ignored_with_default_role" {
  command = plan
  variables {
    execution_role = "arn:aws:iam::123456789012:role/budget-actions"
  }
  assert {
    condition = length(module.execution_role) == 1 && alltrue([
      for action in aws_budgets_budget_action.this :
      action.execution_role_arn == "arn:aws:iam::123456789012:role/budget-budget-test-execution"
    ])
    error_message = "`execution_role` must be ignored while `default_execution_role.enabled` is `true`."
  }
}

run "external_execution_role" {
  command = plan
  variables {
    default_execution_role = {
      enabled = false
    }
    execution_role = "arn:aws:iam::123456789012:role/budget-actions"
  }
  assert {
    condition     = length(module.execution_role) == 0 && length(data.aws_caller_identity.this) == 0
    error_message = "The default execution role must not be created when `default_execution_role.enabled` is `false`."
  }
  assert {
    condition = length(aws_budgets_budget_action.this) == 2 && alltrue([
      for action in aws_budgets_budget_action.this :
      action.execution_role_arn == "arn:aws:iam::123456789012:role/budget-actions"
    ])
    error_message = "All actions must use `execution_role` when the default execution role is disabled."
  }
  assert {
    condition     = output.execution_role.arn == "arn:aws:iam::123456789012:role/budget-actions" && output.execution_role.name == null
    error_message = "`execution_role` output must expose the ARN of `execution_role` without a name."
  }
}

run "missing_execution_role" {
  command = plan
  variables {
    default_execution_role = {
      enabled = false
    }
  }
  expect_failures = [var.execution_role]
}

run "actions_on_ri_budget" {
  command = plan
  variables {
    type  = "RI_UTILIZATION"
    limit = null
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Relational Database Service"]
        },
      ]
    }
  }
  expect_failures = [var.actions]
}
