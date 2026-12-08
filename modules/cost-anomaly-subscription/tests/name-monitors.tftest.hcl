mock_provider "aws" {}
mock_provider "telemetry" {}

variables {
  name = "name-monitors-test"
  monitors = [
    "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
  ]
  frequency = "DAILY"
  emails    = ["finops@example.com"]
  threshold = {
    absolute = 100
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "tag_safe_name" {
  command = plan
  variables {
    name = "Cost Anomaly: prod/daily @finops+alerts=1_v.2"
  }
  assert {
    condition     = aws_ce_anomaly_subscription.this.name == var.name && aws_ce_anomaly_subscription.this.tags["Name"] == var.name
    error_message = "A name with spaces and `_.:/=+-@` must be accepted and used as both the name and the `Name` tag."
  }
}

run "invalid_name" {
  command = plan
  variables {
    name = "cost-anomaly#daily"
  }
  expect_failures = [var.name]
}

run "monitors_in_order" {
  command = plan
  variables {
    monitors = [
      "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
      "arn:aws:ce::123456789012:anomalymonitor/66666666-7777-8888-9999-000000000000",
    ]
  }
  assert {
    condition     = aws_ce_anomaly_subscription.this.monitor_arn_list == var.monitors
    error_message = "`monitors` must be passed unchanged to `monitor_arn_list`."
  }
}

run "duplicate_monitors" {
  command = plan
  variables {
    monitors = [
      "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
      "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
    ]
  }
  expect_failures = [var.monitors]
}
