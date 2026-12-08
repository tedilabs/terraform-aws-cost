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
  name = "source-views-test"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "default_primary_view" {
  command = plan
  assert {
    condition     = aws_billing_view.this.source_views == tolist(["arn:aws:billing::123456789012:billingview/primary"])
    error_message = "Without `source_views`, the view must use the primary billing view of the current account."
  }
  assert {
    condition     = terraform_data.source_views.input == aws_billing_view.this.source_views
    error_message = "The replacement trigger must track the source views of the view."
  }
}

run "explicit_views_deduplicated_and_sorted" {
  command = plan
  variables {
    source_views = [
      "arn:aws:billing::210987654321:billingview/primary",
      "arn:aws:billing::123456789012:billingview/custom-b",
      "arn:aws:billing::123456789012:billingview/custom-a",
      "arn:aws:billing::123456789012:billingview/custom-b",
    ]
  }
  assert {
    condition = aws_billing_view.this.source_views == tolist([
      "arn:aws:billing::123456789012:billingview/custom-a",
      "arn:aws:billing::123456789012:billingview/custom-b",
      "arn:aws:billing::210987654321:billingview/primary",
    ])
    error_message = "Explicit `source_views` must be deduplicated and sorted."
  }
  assert {
    condition     = terraform_data.source_views.input == aws_billing_view.this.source_views
    error_message = "The replacement trigger must track the deduplicated and sorted source views."
  }
}

run "ten_distinct_views_with_duplicate" {
  command = plan
  variables {
    source_views = concat(
      [for i in range(10) : "arn:aws:billing::${100000000000 + i}:billingview/primary"],
      ["arn:aws:billing::100000000000:billingview/primary"],
    )
  }
  assert {
    condition     = length(aws_billing_view.this.source_views) == 10
    error_message = "Duplicates must not count towards the limit of 10 distinct source views."
  }
}

run "eleven_distinct_views" {
  command = plan
  variables {
    source_views = [for i in range(11) : "arn:aws:billing::${100000000000 + i}:billingview/primary"]
  }
  expect_failures = [var.source_views]
}

run "malformed_view_arn" {
  command = plan
  variables {
    source_views = ["arn:aws:billing:us-east-1:123456789012:billingview/primary"]
  }
  expect_failures = [var.source_views]
}

run "invalid_name" {
  command = plan
  variables {
    name = "source/views"
  }
  expect_failures = [var.name]
}
