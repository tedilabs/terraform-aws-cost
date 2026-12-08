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
  name  = "query-test"
  table = "COST_AND_USAGE_REPORT"
  delivery_s3_bucket = {
    name   = "data-export-bucket"
    region = "us-east-1"
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "columns_in_order" {
  command = plan
  variables {
    columns = [
      "line_item_usage_start_date",
      "identity_line_item_id",
      "line_item_unblended_cost",
    ]
  }
  assert {
    condition     = aws_bcmdataexports_export.this.export[0].data_query[0].query_statement == "SELECT line_item_usage_start_date, identity_line_item_id, line_item_unblended_cost FROM COST_AND_USAGE_REPORT"
    error_message = "The query must select the columns in the given order from the table."
  }
  assert {
    condition     = output.query == "SELECT line_item_usage_start_date, identity_line_item_id, line_item_unblended_cost FROM COST_AND_USAGE_REPORT"
    error_message = "The `query` output must be the rendered query."
  }
}

run "attribute_column" {
  command = plan
  variables {
    columns = [
      "product.from_location",
      "line_item_unblended_cost",
    ]
  }
  assert {
    condition     = aws_bcmdataexports_export.this.export[0].data_query[0].query_statement == "SELECT product.from_location, line_item_unblended_cost FROM COST_AND_USAGE_REPORT"
    error_message = "A `<column>.<attribute>` column must be rendered unchanged."
  }
}


###################################################
# Column Validation
###################################################

run "reject_space" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost line_item_usage_amount"]
  }
  expect_failures = [var.columns]
}

run "reject_alias" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost AS cost"]
  }
  expect_failures = [var.columns]
}

run "reject_where" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost FROM COST_AND_USAGE_REPORT WHERE line_item_usage_amount > 0"]
  }
  expect_failures = [var.columns]
}

run "reject_comment" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost--"]
  }
  expect_failures = [var.columns]
}

run "reject_quote" {
  command = plan
  variables {
    columns = ["\"line_item_unblended_cost\""]
  }
  expect_failures = [var.columns]
}

run "reject_comma" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost,line_item_usage_amount"]
  }
  expect_failures = [var.columns]
}

run "reject_semicolon" {
  command = plan
  variables {
    columns = ["line_item_unblended_cost;DROP"]
  }
  expect_failures = [var.columns]
}

run "reject_wildcard" {
  command = plan
  variables {
    columns = ["*"]
  }
  expect_failures = [var.columns]
}

run "reject_nested_attribute" {
  command = plan
  variables {
    columns = ["product.from_location.name"]
  }
  expect_failures = [var.columns]
}

run "reject_duplicate" {
  command = plan
  variables {
    columns = [
      "line_item_unblended_cost",
      "line_item_unblended_cost",
    ]
  }
  expect_failures = [var.columns]
}
