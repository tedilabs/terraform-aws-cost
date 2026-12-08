mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

mock_provider "telemetry" {}

variables {
  name = "filter-test"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "no_filter" {
  command = plan
  assert {
    condition     = length(aws_billing_view.this.data_filter_expression) == 0
    error_message = "An empty `filter` must not render `data_filter_expression`."
  }
}

run "linked_accounts" {
  command = plan
  variables {
    filter = {
      linked_accounts = ["222222222222", "111111111111"]
    }
  }
  assert {
    condition = (length(aws_billing_view.this.data_filter_expression[0].dimensions) == 1
      && aws_billing_view.this.data_filter_expression[0].dimensions[0].key == "LINKED_ACCOUNT"
      && aws_billing_view.this.data_filter_expression[0].dimensions[0].values == toset(["111111111111", "222222222222"])
    )
    error_message = "`filter.linked_accounts` must render a single `LINKED_ACCOUNT` dimension with the account IDs."
  }
  assert {
    condition = (length(aws_billing_view.this.data_filter_expression[0].tags) == 0
      && length(aws_billing_view.this.data_filter_expression[0].time_range) == 0
    )
    error_message = "`filter.linked_accounts` alone must not render `tags` or `time_range`."
  }
}

run "tags" {
  command = plan
  variables {
    filter = {
      tags = {
        key    = "team"
        values = ["platform", "finops"]
      }
    }
  }
  assert {
    condition = (length(aws_billing_view.this.data_filter_expression[0].tags) == 1
      && aws_billing_view.this.data_filter_expression[0].tags[0].key == "team"
      && toset(aws_billing_view.this.data_filter_expression[0].tags[0].values) == toset(["finops", "platform"])
    )
    error_message = "`filter.tags` must render a single `tags` block with the key and values."
  }
  assert {
    condition     = length(aws_billing_view.this.data_filter_expression[0].dimensions) == 0
    error_message = "`filter.tags` alone must not render `dimensions`."
  }
}

run "time_range" {
  command = plan
  variables {
    filter = {
      time_range = {
        start = "2026-01-01T00:00:00Z"
        end   = "2026-12-31T23:59:59Z"
      }
    }
  }
  assert {
    condition = (length(aws_billing_view.this.data_filter_expression[0].time_range) == 1
      && aws_billing_view.this.data_filter_expression[0].time_range[0].begin_date_inclusive == "2026-01-01T00:00:00Z"
      && aws_billing_view.this.data_filter_expression[0].time_range[0].end_date_inclusive == "2026-12-31T23:59:59Z"
    )
    error_message = "`filter.time_range` must render `start` and `end` as `begin_date_inclusive` and `end_date_inclusive`."
  }
}

run "too_many_linked_accounts" {
  command = plan
  variables {
    filter = {
      linked_accounts = [for i in range(201) : tostring(100000000000 + i)]
    }
  }
  expect_failures = [var.filter]
}

run "invalid_linked_account" {
  command = plan
  variables {
    filter = {
      linked_accounts = ["12345678901"]
    }
  }
  expect_failures = [var.filter]
}

run "tags_without_values" {
  command = plan
  variables {
    filter = {
      tags = {
        key    = "team"
        values = []
      }
    }
  }
  expect_failures = [var.filter]
}

run "time_range_start_after_end" {
  command = plan
  variables {
    filter = {
      time_range = {
        start = "2026-12-31T00:00:00Z"
        end   = "2026-01-01T00:00:00Z"
      }
    }
  }
  expect_failures = [var.filter]
}
