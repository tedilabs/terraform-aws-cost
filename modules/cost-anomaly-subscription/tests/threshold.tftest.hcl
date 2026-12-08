mock_provider "aws" {}
mock_provider "telemetry" {}

variables {
  name = "threshold-test"
  monitors = [
    "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
  ]
  frequency = "DAILY"
  emails    = ["finops@example.com"]
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "absolute_only" {
  command = plan
  variables {
    threshold = {
      absolute = 100.25
    }
  }
  assert {
    condition = (
      length(aws_ce_anomaly_subscription.this.threshold_expression[0].and) == 0
      && length(aws_ce_anomaly_subscription.this.threshold_expression[0].or) == 0
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].key == "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].match_options == toset(["GREATER_THAN_OR_EQUAL"])
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].values == toset(["100.25"])
    )
    error_message = "`absolute` only must render a single ANOMALY_TOTAL_IMPACT_ABSOLUTE dimension at the root with the value as a string."
  }
  assert {
    condition     = output.threshold.absolute == 100.25 && output.threshold.percentage == null && output.threshold.operator == null
    error_message = "The `threshold` output must return `absolute` only, without `operator`."
  }
}

run "percentage_only" {
  command = plan
  variables {
    threshold = {
      percentage = 40
      # Ignored with a single threshold.
      operator = "OR"
    }
  }
  assert {
    condition = (
      length(aws_ce_anomaly_subscription.this.threshold_expression[0].and) == 0
      && length(aws_ce_anomaly_subscription.this.threshold_expression[0].or) == 0
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].key == "ANOMALY_TOTAL_IMPACT_PERCENTAGE"
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].match_options == toset(["GREATER_THAN_OR_EQUAL"])
      && aws_ce_anomaly_subscription.this.threshold_expression[0].dimension[0].values == toset(["40"])
    )
    error_message = "`percentage` only must render a single ANOMALY_TOTAL_IMPACT_PERCENTAGE dimension at the root, regardless of `operator`."
  }
  assert {
    condition     = output.threshold.absolute == null && output.threshold.percentage == 40 && output.threshold.operator == null
    error_message = "The `threshold` output must return `percentage` only, without `operator`."
  }
}

run "both_with_default_and" {
  command = plan
  variables {
    threshold = {
      absolute   = 100
      percentage = 40.5
    }
  }
  assert {
    condition = (
      length(aws_ce_anomaly_subscription.this.threshold_expression[0].dimension) == 0
      && length(aws_ce_anomaly_subscription.this.threshold_expression[0].or) == 0
      && {
        for expression in aws_ce_anomaly_subscription.this.threshold_expression[0].and :
        expression.dimension[0].key => expression.dimension[0].values
        if expression.dimension[0].match_options == toset(["GREATER_THAN_OR_EQUAL"])
        } == {
        ANOMALY_TOTAL_IMPACT_ABSOLUTE   = toset(["100"])
        ANOMALY_TOTAL_IMPACT_PERCENTAGE = toset(["40.5"])
      }
    )
    error_message = "Both thresholds without `operator` must render two dimensions under `and` (the default), with the values as strings."
  }
  assert {
    condition     = output.threshold.absolute == 100 && output.threshold.percentage == 40.5 && output.threshold.operator == "AND"
    error_message = "The `threshold` output must return both thresholds with `operator` of `AND`."
  }
}

run "both_with_or" {
  command = plan
  variables {
    threshold = {
      absolute   = 0.01
      percentage = 10000000000
      operator   = "OR"
    }
  }
  assert {
    condition = (
      length(aws_ce_anomaly_subscription.this.threshold_expression[0].dimension) == 0
      && length(aws_ce_anomaly_subscription.this.threshold_expression[0].and) == 0
      && {
        for expression in aws_ce_anomaly_subscription.this.threshold_expression[0].or :
        expression.dimension[0].key => expression.dimension[0].values
        if expression.dimension[0].match_options == toset(["GREATER_THAN_OR_EQUAL"])
        } == {
        ANOMALY_TOTAL_IMPACT_ABSOLUTE   = toset(["0.01"])
        ANOMALY_TOTAL_IMPACT_PERCENTAGE = toset(["10000000000"])
      }
    )
    error_message = "Both thresholds with `operator` of `OR` must render two dimensions under `or`, with the values as plain decimal strings."
  }
  assert {
    condition     = output.threshold.absolute == 0.01 && output.threshold.percentage == 10000000000 && output.threshold.operator == "OR"
    error_message = "The `threshold` output must return both thresholds with `operator` of `OR`."
  }
}

run "no_threshold" {
  command = plan
  variables {
    threshold = {
      operator = "OR"
    }
  }
  expect_failures = [var.threshold]
}

run "more_than_two_decimals" {
  command = plan
  variables {
    threshold = {
      absolute = 100.125
    }
  }
  expect_failures = [var.threshold]
}

run "negative_threshold" {
  command = plan
  variables {
    threshold = {
      percentage = -1
    }
  }
  expect_failures = [var.threshold]
}
