mock_provider "aws" {}

mock_provider "telemetry" {}

variables {
  name = "budget-test"
  limit = {
    amount = 100
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "cost_without_filter" {
  command = plan
  assert {
    condition     = terraform_data.replace_trigger.input.type == "COST" && terraform_data.replace_trigger.input.filter == "NONE"
    error_message = "The replace trigger of a `COST` budget without conditions must be `{type = COST, filter = NONE}`."
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.filter_expression) == 0,
      length(aws_budgets_budget.this.cost_filter) == 0,
      aws_budgets_budget.this.metrics == null,
    ])
    error_message = "A budget without conditions must render no `filter_expression`, no `cost_filter` and no `metrics`."
  }
}

run "single_condition_at_root" {
  command = plan
  variables {
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Elastic Compute Cloud - Compute"]
        },
      ]
    }
  }
  assert {
    condition     = terraform_data.replace_trigger.input.type == "COST" && terraform_data.replace_trigger.input.filter == "EXPRESSION"
    error_message = "The replace trigger of a `COST` budget with conditions must be `{type = COST, filter = EXPRESSION}`."
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.filter_expression[0].and) == 0,
      length(aws_budgets_budget.this.filter_expression[0].not) == 0,
      aws_budgets_budget.this.filter_expression[0].dimensions[0].key == "SERVICE",
      toset(aws_budgets_budget.this.filter_expression[0].dimensions[0].values) == toset(["Amazon Elastic Compute Cloud - Compute"]),
      aws_budgets_budget.this.filter_expression[0].dimensions[0].match_options == null,
    ])
    error_message = "A single condition must be rendered at the root of `filter_expression`, without `and` or `not`, and empty `match_options` must be omitted."
  }
  assert {
    condition     = one(aws_budgets_budget.this.metrics) == "UnblendedCost" && length(aws_budgets_budget.this.cost_filter) == 0
    error_message = "A `COST` budget with conditions must default `metrics` to `UnblendedCost` and render no `cost_filter`."
  }
}

run "single_negated_condition" {
  command = plan
  variables {
    filter = {
      tags = [
        {
          key     = "environment"
          values  = ["sandbox"]
          negated = true
        },
      ]
    }
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.filter_expression[0].tags) == 0,
      length(aws_budgets_budget.this.filter_expression[0].and) == 0,
      aws_budgets_budget.this.filter_expression[0].not[0].tags[0].key == "environment",
      toset(aws_budgets_budget.this.filter_expression[0].not[0].tags[0].values) == toset(["sandbox"]),
    ])
    error_message = "A single negated condition must be wrapped in `not` at the root of `filter_expression`."
  }
}

run "multiple_conditions_under_and" {
  command = plan
  variables {
    metric = "AMORTIZED_COST"
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Elastic Compute Cloud - Compute"]
        },
        {
          key     = "RECORD_TYPE"
          values  = ["Credit", "Refund"]
          negated = true
        },
      ]
      tags = [
        {
          key           = "team"
          values        = ["platform"]
          match_options = ["EQUALS"]
        },
      ]
      cost_categories = [
        {
          key    = "project"
          values = ["alpha"]
        },
      ]
    }
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.filter_expression[0].and) == 4,
      length(aws_budgets_budget.this.filter_expression[0].dimensions) == 0,
      length(aws_budgets_budget.this.filter_expression[0].tags) == 0,
      length(aws_budgets_budget.this.filter_expression[0].cost_categories) == 0,
      length(aws_budgets_budget.this.filter_expression[0].not) == 0,
    ])
    error_message = "Multiple conditions must be combined under `and`, with nothing else at the root of `filter_expression`."
  }
  assert {
    condition = alltrue([
      aws_budgets_budget.this.filter_expression[0].and[0].dimensions[0].key == "SERVICE",
      length(aws_budgets_budget.this.filter_expression[0].and[0].not) == 0,
      aws_budgets_budget.this.filter_expression[0].and[1].not[0].dimensions[0].key == "RECORD_TYPE",
      toset(aws_budgets_budget.this.filter_expression[0].and[1].not[0].dimensions[0].values) == toset(["Credit", "Refund"]),
      length(aws_budgets_budget.this.filter_expression[0].and[1].dimensions) == 0,
      aws_budgets_budget.this.filter_expression[0].and[2].tags[0].key == "team",
      one(aws_budgets_budget.this.filter_expression[0].and[2].tags[0].match_options) == "EQUALS",
      aws_budgets_budget.this.filter_expression[0].and[3].cost_categories[0].key == "project",
    ])
    error_message = "Each operand of `and` must hold one condition in the order of dimensions, tags and cost categories, with a negated condition wrapped in `not`."
  }
  assert {
    condition     = one(aws_budgets_budget.this.metrics) == "AmortizedCost"
    error_message = "An explicit `metric` must be rendered as its AWS name (`AmortizedCost`)."
  }
}

run "usage_with_filter" {
  command = plan
  variables {
    type = "USAGE"
    limit = {
      amount = 100
      unit   = "Hrs"
    }
    filter = {
      dimensions = [
        {
          key    = "USAGE_TYPE_GROUP"
          values = ["EC2: Running Hours"]
        },
      ]
    }
  }
  assert {
    condition     = terraform_data.replace_trigger.input.type == "USAGE" && terraform_data.replace_trigger.input.filter == "EXPRESSION"
    error_message = "The replace trigger of a `USAGE` budget with conditions must be `{type = USAGE, filter = EXPRESSION}`."
  }
  assert {
    condition     = one(aws_budgets_budget.this.metrics) == "UsageQuantity"
    error_message = "A `USAGE` budget with conditions must default `metrics` to `UsageQuantity`."
  }
}

run "ri_service_filter" {
  command = plan
  variables {
    type  = "RI_COVERAGE"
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
  assert {
    condition     = terraform_data.replace_trigger.input.type == "RI_COVERAGE" && terraform_data.replace_trigger.input.filter == "SERVICE"
    error_message = "The replace trigger of an RI budget must be `{type = RI_COVERAGE, filter = SERVICE}`."
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.cost_filter) == 1,
      one(aws_budgets_budget.this.cost_filter).name == "Service",
      toset(one(aws_budgets_budget.this.cost_filter).values) == toset(["Amazon Relational Database Service"]),
    ])
    error_message = "An RI budget must render a single `Service` cost filter with the value of the `SERVICE` dimension."
  }
  assert {
    condition     = length(aws_budgets_budget.this.filter_expression) == 0 && aws_budgets_budget.this.metrics == null
    error_message = "An RI budget must render no `filter_expression` and no `metrics`."
  }
}

run "savings_plans_without_filter" {
  command = plan
  variables {
    type  = "SAVINGS_PLANS_UTILIZATION"
    limit = null
  }
  assert {
    condition     = terraform_data.replace_trigger.input.type == "SAVINGS_PLANS_UTILIZATION" && terraform_data.replace_trigger.input.filter == "NONE"
    error_message = "The replace trigger of a Savings Plans budget must be `{type = SAVINGS_PLANS_UTILIZATION, filter = NONE}`."
  }
  assert {
    condition = alltrue([
      length(aws_budgets_budget.this.filter_expression) == 0,
      length(aws_budgets_budget.this.cost_filter) == 0,
      aws_budgets_budget.this.metrics == null,
    ])
    error_message = "A Savings Plans budget must render no `filter_expression`, no `cost_filter` and no `metrics`."
  }
}

run "metric_without_filter" {
  command = plan
  variables {
    metric = "AMORTIZED_COST"
  }
  expect_failures = [var.metric]
}

run "ri_filter_with_multiple_services" {
  command = plan
  variables {
    type  = "RI_UTILIZATION"
    limit = null
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Relational Database Service", "Amazon ElastiCache"]
        },
      ]
    }
  }
  expect_failures = [var.filter]
}

run "savings_plans_with_filter" {
  command = plan
  variables {
    type  = "SAVINGS_PLANS_COVERAGE"
    limit = null
    filter = {
      dimensions = [
        {
          key    = "REGION"
          values = ["us-east-1"]
        },
      ]
    }
  }
  expect_failures = [var.filter]
}
