mock_provider "aws" {}
mock_provider "telemetry" {}

variables {
  name = "subscriber-test"
  monitors = [
    "arn:aws:ce::123456789012:anomalymonitor/11111111-2222-3333-4444-555555555555",
  ]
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

run "daily_emails" {
  command = plan
  variables {
    frequency = "DAILY"
    emails    = ["finops@example.com", "billing@example.com"]
  }
  assert {
    condition = aws_ce_anomaly_subscription.this.subscriber == toset([
      { type = "EMAIL", address = "finops@example.com" },
      { type = "EMAIL", address = "billing@example.com" },
    ])
    error_message = "`DAILY` with `emails` must render one `EMAIL` subscriber per email address and no `SNS` subscriber."
  }
  assert {
    condition     = output.emails == toset(["finops@example.com", "billing@example.com"]) && output.sns_topic == null
    error_message = "The `emails` output must list the email addresses, and the `sns_topic` output must be null."
  }
}

run "weekly_emails" {
  command = plan
  variables {
    frequency = "WEEKLY"
    emails    = ["finops@example.com"]
  }
  assert {
    condition = aws_ce_anomaly_subscription.this.frequency == "WEEKLY" && aws_ce_anomaly_subscription.this.subscriber == toset([
      { type = "EMAIL", address = "finops@example.com" },
    ])
    error_message = "`WEEKLY` with `emails` must render one `EMAIL` subscriber per email address and no `SNS` subscriber."
  }
}

run "immediate_sns_topic" {
  command = plan
  variables {
    frequency = "IMMEDIATE"
    sns_topic = "arn:aws:sns:us-east-1:123456789012:cost-anomaly-alerts"
  }
  assert {
    condition = aws_ce_anomaly_subscription.this.subscriber == toset([
      { type = "SNS", address = "arn:aws:sns:us-east-1:123456789012:cost-anomaly-alerts" },
    ])
    error_message = "`IMMEDIATE` with `sns_topic` must render exactly one `SNS` subscriber and no `EMAIL` subscriber."
  }
  assert {
    condition     = output.sns_topic == var.sns_topic && length(output.emails) == 0
    error_message = "The `sns_topic` output must be the topic ARN, and the `emails` output must be empty."
  }
}

run "immediate_with_emails" {
  command = plan
  variables {
    frequency = "IMMEDIATE"
    emails    = ["finops@example.com"]
    sns_topic = "arn:aws:sns:us-east-1:123456789012:cost-anomaly-alerts"
  }
  expect_failures = [var.emails]
}

run "immediate_without_sns_topic" {
  command = plan
  variables {
    frequency = "IMMEDIATE"
  }
  expect_failures = [var.sns_topic]
}

run "daily_with_sns_topic" {
  command = plan
  variables {
    frequency = "DAILY"
    emails    = ["finops@example.com"]
    sns_topic = "arn:aws:sns:us-east-1:123456789012:cost-anomaly-alerts"
  }
  expect_failures = [var.sns_topic]
}

run "daily_without_emails" {
  command = plan
  variables {
    frequency = "DAILY"
  }
  expect_failures = [var.emails]
}

run "too_many_emails" {
  command = plan
  variables {
    frequency = "WEEKLY"
    emails    = [for i in range(11) : "finops-${i}@example.com"]
  }
  expect_failures = [var.emails]
}

run "malformed_email" {
  command = plan
  variables {
    frequency = "DAILY"
    emails    = ["finops.example.com"]
  }
  expect_failures = [var.emails]
}

run "malformed_sns_topic" {
  command = plan
  variables {
    frequency = "IMMEDIATE"
    sns_topic = "arn:aws:sqs:us-east-1:123456789012:cost-anomaly-alerts"
  }
  expect_failures = [var.sns_topic]
}
