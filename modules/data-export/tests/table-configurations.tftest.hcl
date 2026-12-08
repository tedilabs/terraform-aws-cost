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
  name    = "table-configurations-test"
  table   = "COST_AND_USAGE_REPORT"
  columns = ["line_item_unblended_cost"]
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

run "cur_defaults" {
  command = plan
  assert {
    condition = jsonencode(aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations) == jsonencode({
      COST_AND_USAGE_REPORT = {
        TIME_GRANULARITY                      = "HOURLY"
        INCLUDE_RESOURCES                     = "FALSE"
        INCLUDE_SPLIT_COST_ALLOCATION_DATA    = "FALSE"
        INCLUDE_MANUAL_DISCOUNT_COMPATIBILITY = "FALSE"
        INCLUDE_CAPACITY_RESERVATION_DATA     = "FALSE"
        INCLUDE_IAM_PRINCIPAL_DATA            = "FALSE"
        BILLING_VIEW_ARN                      = "arn:aws:billing::123456789012:billingview/primary"
      }
    })
    error_message = "Every CUR 2.0 table configuration must be rendered, with `BILLING_VIEW_ARN` defaulting to the primary billing view of the current account."
  }
  assert {
    condition     = output.billing_view == "arn:aws:billing::123456789012:billingview/primary"
    error_message = "The `billing_view` output must be the primary billing view of the current account."
  }
}

run "cur_all_options_enabled" {
  command = plan
  variables {
    cur = {
      time_granularity                      = "DAILY"
      resources_enabled                     = true
      split_cost_allocation_data_enabled    = true
      manual_discount_compatibility_enabled = true
      capacity_reservation_data_enabled     = true
      iam_principal_data_enabled            = true
    }
  }
  assert {
    condition = jsonencode(aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations) == jsonencode({
      COST_AND_USAGE_REPORT = {
        TIME_GRANULARITY                      = "DAILY"
        INCLUDE_RESOURCES                     = "TRUE"
        INCLUDE_SPLIT_COST_ALLOCATION_DATA    = "TRUE"
        INCLUDE_MANUAL_DISCOUNT_COMPATIBILITY = "TRUE"
        INCLUDE_CAPACITY_RESERVATION_DATA     = "TRUE"
        INCLUDE_IAM_PRINCIPAL_DATA            = "TRUE"
        BILLING_VIEW_ARN                      = "arn:aws:billing::123456789012:billingview/primary"
      }
    })
    error_message = "Each enabled `cur` option must be rendered as `TRUE`, and `time_granularity` must be passed unchanged."
  }
}

run "cur_explicit_billing_view" {
  command = plan
  variables {
    billing_view = "arn:aws:billing::123456789012:billingview/billing-group-111122223333"
  }
  assert {
    condition     = aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations["COST_AND_USAGE_REPORT"]["BILLING_VIEW_ARN"] == var.billing_view
    error_message = "An explicit `billing_view` must be used unchanged."
  }
  assert {
    condition     = output.billing_view == var.billing_view
    error_message = "The `billing_view` output must be the explicit `billing_view`."
  }
}

run "focus_1_2" {
  command = plan
  variables {
    table   = "FOCUS_1_2_AWS"
    columns = ["BilledCost"]
    focus = {
      time_granularity = "DAILY"
    }
  }
  assert {
    condition = jsonencode(aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations) == jsonencode({
      FOCUS_1_2_AWS = {
        TIME_GRANULARITY = "DAILY"
      }
    })
    error_message = "Only the FOCUS 1.2 table configurations must be rendered for `FOCUS_1_2_AWS`."
  }
  assert {
    condition     = length(data.aws_caller_identity.this) == 0 && output.billing_view == null
    error_message = "The billing view must not be looked up for a table other than `COST_AND_USAGE_REPORT`."
  }
}

run "cost_optimization_recommendations" {
  command = plan
  variables {
    table   = "COST_OPTIMIZATION_RECOMMENDATIONS"
    columns = ["recommendation_id"]
    cost_optimization_recommendations = {
      all_recommendations_enabled = true
      filter                      = "{ \"regions\": [\"us-east-1\"], \"accountIds\": [\"123456789012\"] }"
    }
  }
  assert {
    condition = jsonencode(aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations) == jsonencode({
      COST_OPTIMIZATION_RECOMMENDATIONS = {
        INCLUDE_ALL_RECOMMENDATIONS = "TRUE"
        FILTER                      = "{\"accountIds\":[\"123456789012\"],\"regions\":[\"us-east-1\"]}"
      }
    })
    error_message = "Every cost optimization recommendations table configuration must be rendered, with `FILTER` normalized."
  }
}

run "empty_configuration" {
  command = plan
  variables {
    table   = "CARBON_EMISSIONS"
    columns = ["total_mbm_emissions_value"]
  }
  assert {
    condition = jsonencode(aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations) == jsonencode({
      CARBON_EMISSIONS = {}
    })
    error_message = "An empty table configuration must be rendered for a table without table configurations."
  }
}

run "reject_custom_billing_view" {
  command = plan
  variables {
    billing_view = "arn:aws:billing::123456789012:billingview/custom-abcd1234"
  }
  expect_failures = [var.billing_view]
}

run "reject_billing_view_on_non_cur_table" {
  command = plan
  variables {
    table        = "FOCUS_1_2_AWS"
    columns      = ["BilledCost"]
    billing_view = "arn:aws:billing::123456789012:billingview/primary"
  }
  expect_failures = [var.billing_view]
}

run "reject_split_cost_allocation_data_on_billing_group_view" {
  command = plan
  variables {
    billing_view = "arn:aws:billing::123456789012:billingview/billing-group-111122223333"
    cur = {
      split_cost_allocation_data_enabled = true
    }
  }
  expect_failures = [var.cur]
}

run "reject_invalid_filter" {
  command = plan
  variables {
    table   = "COST_OPTIMIZATION_RECOMMENDATIONS"
    columns = ["recommendation_id"]
    cost_optimization_recommendations = {
      filter = "[]"
    }
  }
  expect_failures = [var.cost_optimization_recommendations]
}
