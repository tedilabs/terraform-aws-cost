mock_provider "aws" {}
mock_provider "telemetry" {}

variables {
  name = "aws-managed-test"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "service_by_default" {
  command = plan
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_type == "DIMENSIONAL" && aws_ce_anomaly_monitor.this.monitor_dimension == "SERVICE"
    error_message = "The defaults must create a DIMENSIONAL monitor for the SERVICE dimension."
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_specification == null && terraform_data.replace_trigger.input == null
    error_message = "AWS managed monitors must not render a specification or a replacement trigger input."
  }
  assert {
    condition     = output.type == "AWS_MANAGED" && output.dimension == "SERVICE" && output.specification == null
    error_message = "Outputs must map the monitor back to `AWS_MANAGED`, `SERVICE` and no specification."
  }
}

run "linked_account" {
  command = plan
  variables {
    type      = "AWS_MANAGED"
    dimension = "LINKED_ACCOUNT"
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_type == "DIMENSIONAL" && aws_ce_anomaly_monitor.this.monitor_dimension == "LINKED_ACCOUNT"
    error_message = "`dimension` must be passed unchanged to a DIMENSIONAL monitor."
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.monitor_specification == null && terraform_data.replace_trigger.input == null
    error_message = "AWS managed monitors must not render a specification or a replacement trigger input."
  }
  assert {
    condition     = output.type == "AWS_MANAGED" && output.dimension == "LINKED_ACCOUNT"
    error_message = "Outputs must map the monitor back to `AWS_MANAGED` and `LINKED_ACCOUNT`."
  }
}
