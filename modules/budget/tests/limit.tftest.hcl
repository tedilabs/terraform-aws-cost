mock_provider "aws" {}

mock_provider "telemetry" {}

variables {
  name = "budget-test"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "integer_limit" {
  command = plan
  variables {
    limit = {
      amount = 1000
    }
  }
  assert {
    condition     = aws_budgets_budget.this.limit_amount == "1000.0"
    error_message = "An integer `limit.amount` must be rendered with one decimal place (`1000.0`), as AWS Budgets returns it."
  }
  assert {
    condition     = aws_budgets_budget.this.limit_unit == "USD"
    error_message = "`limit.unit` must default to `USD` for `COST` budgets."
  }
}

run "fractional_limit" {
  command = plan
  variables {
    limit = {
      amount = 3500.5
    }
  }
  assert {
    condition     = aws_budgets_budget.this.limit_amount == "3500.5"
    error_message = "A fractional `limit.amount` must be rendered unchanged (`3500.5`)."
  }
}

run "usage_limit" {
  command = plan
  variables {
    type = "USAGE"
    limit = {
      amount = 250
      unit   = "GB"
    }
  }
  assert {
    condition     = aws_budgets_budget.this.limit_amount == "250.0" && aws_budgets_budget.this.limit_unit == "GB"
    error_message = "The limit of `USAGE` budgets must be rendered as `250.0` with the explicit `limit.unit`."
  }
}

run "planned_limits" {
  command = plan
  variables {
    planned_limits = [
      {
        start  = "2027-01-01_00:00"
        amount = 1000
      },
      {
        start  = "2027-02-01_00:00"
        amount = 3500.5
      },
    ]
  }
  assert {
    condition = toset([
      for limit in aws_budgets_budget.this.planned_limit :
      limit.amount
    ]) == toset(["1000.0", "3500.5"])
    error_message = "The amounts of `planned_limits` must be rendered as AWS Budgets returns them (`1000.0`, `3500.5`)."
  }
  assert {
    condition = alltrue([
      for limit in aws_budgets_budget.this.planned_limit :
      limit.unit == "USD"
    ])
    error_message = "`unit` of `planned_limits` must default to `USD` for `COST` budgets."
  }
}

run "historical_auto_adjust" {
  command = plan
  variables {
    auto_adjust = {
      type             = "HISTORICAL"
      lookback_periods = 6
    }
  }
  assert {
    condition = alltrue([
      aws_budgets_budget.this.auto_adjust_data[0].auto_adjust_type == "HISTORICAL",
      aws_budgets_budget.this.auto_adjust_data[0].historical_options[0].budget_adjustment_period == 6,
      length(aws_budgets_budget.this.planned_limit) == 0,
    ])
    error_message = "A `HISTORICAL` `auto_adjust` must render `auto_adjust_data` with `lookback_periods` as the adjustment period."
  }
}

run "ri_utilization_fixed_limit" {
  command = plan
  variables {
    type = "RI_UTILIZATION"
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Relational Database Service"]
        },
      ]
    }
    notifications = [
      {
        threshold = 80
        emails    = ["finops@example.com"]
      },
    ]
  }
  assert {
    condition     = aws_budgets_budget.this.limit_amount == "100.0" && aws_budgets_budget.this.limit_unit == "PERCENTAGE"
    error_message = "The limit of `RI_UTILIZATION` budgets must be fixed to `100.0` `PERCENTAGE`."
  }
  assert {
    condition     = one(aws_budgets_budget.this.notification).comparison_operator == "LESS_THAN"
    error_message = "`comparison` of `notifications` must default to `LESS_THAN` for the RI budgets."
  }
}

run "savings_plans_coverage_fixed_limit" {
  command = plan
  variables {
    type = "SAVINGS_PLANS_COVERAGE"
  }
  assert {
    condition     = aws_budgets_budget.this.limit_amount == "100.0" && aws_budgets_budget.this.limit_unit == "PERCENTAGE"
    error_message = "The limit of `SAVINGS_PLANS_COVERAGE` budgets must be fixed to `100.0` `PERCENTAGE`."
  }
  assert {
    condition     = length(aws_budgets_budget.this.planned_limit) == 0 && length(aws_budgets_budget.this.auto_adjust_data) == 0
    error_message = "The Savings Plans budgets must not render `planned_limit` or `auto_adjust_data`."
  }
}

run "missing_limit" {
  command = plan
  # INFO: A `COST` budget requires exactly one of `limit`, `planned_limits` and `auto_adjust`.
  expect_failures = [var.limit]
}

run "limit_on_ri_budget" {
  command = plan
  variables {
    type = "RI_COVERAGE"
    limit = {
      amount = 1000
    }
    filter = {
      dimensions = [
        {
          key    = "SERVICE"
          values = ["Amazon Relational Database Service"]
        },
      ]
    }
  }
  expect_failures = [var.limit]
}
