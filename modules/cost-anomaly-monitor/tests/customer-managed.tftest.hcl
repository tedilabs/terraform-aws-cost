mock_provider "aws" {}
mock_provider "telemetry" {}

# INFO: The golden JSON strings pin the rendered specification byte by byte.
# The rendered specification is also the input of `terraform_data.replace_trigger`,
# so any change to it replaces every customer managed monitor on module upgrade.
variables {
  name = "customer-managed-test"
  type = "CUSTOMER_MANAGED"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "linked_accounts" {
  command = plan
  variables {
    specification = {
      linked_accounts = ["222222222222", "111111111111"]
    }
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_type == "CUSTOM" && aws_ce_anomaly_monitor.this.monitor_dimension == null
    error_message = "Customer managed monitors must be CUSTOM monitors without a dimension."
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_specification == "{\"And\":null,\"CostCategories\":null,\"Dimensions\":{\"Key\":\"LINKED_ACCOUNT\",\"MatchOptions\":null,\"Values\":[\"111111111111\",\"222222222222\"]},\"Not\":null,\"Or\":null,\"Tags\":null}"
    error_message = "`linked_accounts` must render the golden Expression JSON with sorted values and explicit nulls."
  }
  assert {
    condition     = terraform_data.replace_trigger.input == "{\"And\":null,\"CostCategories\":null,\"Dimensions\":{\"Key\":\"LINKED_ACCOUNT\",\"MatchOptions\":null,\"Values\":[\"111111111111\",\"222222222222\"]},\"Not\":null,\"Or\":null,\"Tags\":null}"
    error_message = "The replacement trigger input must be the golden Expression JSON for `linked_accounts`."
  }
  assert {
    condition     = output.type == "CUSTOMER_MANAGED" && output.dimension == null
    error_message = "Outputs must map the monitor back to `CUSTOMER_MANAGED` and no dimension."
  }
  assert {
    condition     = output.specification.linked_accounts == toset(["111111111111", "222222222222"]) && output.specification.tags == null && output.specification.cost_categories == null
    error_message = "The `specification` output must map the Expression JSON back to `linked_accounts` only."
  }
}

run "tags" {
  command = plan
  variables {
    specification = {
      tags = {
        key    = "Team"
        values = ["platform", "data"]
      }
    }
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_type == "CUSTOM" && aws_ce_anomaly_monitor.this.monitor_dimension == null
    error_message = "Customer managed monitors must be CUSTOM monitors without a dimension."
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_specification == "{\"And\":null,\"CostCategories\":null,\"Dimensions\":null,\"Not\":null,\"Or\":null,\"Tags\":{\"Key\":\"Team\",\"MatchOptions\":null,\"Values\":[\"data\",\"platform\"]}}"
    error_message = "`tags` must render the golden Expression JSON with sorted values and explicit nulls."
  }
  assert {
    condition     = terraform_data.replace_trigger.input == "{\"And\":null,\"CostCategories\":null,\"Dimensions\":null,\"Not\":null,\"Or\":null,\"Tags\":{\"Key\":\"Team\",\"MatchOptions\":null,\"Values\":[\"data\",\"platform\"]}}"
    error_message = "The replacement trigger input must be the golden Expression JSON for `tags`."
  }
  assert {
    condition     = output.specification.tags.key == "Team" && output.specification.tags.values == toset(["data", "platform"]) && output.specification.linked_accounts == null && output.specification.cost_categories == null
    error_message = "The `specification` output must map the Expression JSON back to `tags` only."
  }
}

run "cost_categories" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = "Business Unit"
        values = ["Platform"]
      }
    }
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_type == "CUSTOM" && aws_ce_anomaly_monitor.this.monitor_dimension == null
    error_message = "Customer managed monitors must be CUSTOM monitors without a dimension."
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_specification == "{\"And\":null,\"CostCategories\":{\"Key\":\"Business Unit\",\"MatchOptions\":null,\"Values\":[\"Platform\"]},\"Dimensions\":null,\"Not\":null,\"Or\":null,\"Tags\":null}"
    error_message = "`cost_categories` must render the golden Expression JSON with explicit nulls."
  }
  assert {
    condition     = terraform_data.replace_trigger.input == "{\"And\":null,\"CostCategories\":{\"Key\":\"Business Unit\",\"MatchOptions\":null,\"Values\":[\"Platform\"]},\"Dimensions\":null,\"Not\":null,\"Or\":null,\"Tags\":null}"
    error_message = "The replacement trigger input must be the golden Expression JSON for `cost_categories`."
  }
  assert {
    condition     = output.specification.cost_categories.key == "Business Unit" && output.specification.cost_categories.values == toset(["Platform"]) && output.specification.linked_accounts == null && output.specification.tags == null
    error_message = "The `specification` output must map the Expression JSON back to `cost_categories` only."
  }
}
