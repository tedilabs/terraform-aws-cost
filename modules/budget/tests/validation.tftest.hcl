mock_provider "aws" {}

mock_provider "telemetry" {}

variables {
  name = "budget-test"
  limit = {
    amount = 100
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "name_with_colon" {
  command = plan
  variables {
    name = "budget:test"
  }
  expect_failures = [var.name]
}

run "notification_without_subscriber" {
  command = plan
  variables {
    notifications = [
      {
        threshold = 80
      },
    ]
  }
  expect_failures = [var.notifications]
}

run "service_catalog_associations" {
  command = plan
  variables {
    service_catalog_associations = [
      {
        name     = "portfolio"
        resource = "port-abcdefghijklm"
      },
      {
        name     = "portfolio-us-west-2"
        region   = "us-west-2"
        resource = "port-abcdefghijklm"
      },
    ]
  }
  assert {
    condition = alltrue([
      length(aws_servicecatalog_budget_resource_association.this) == 2,
      aws_servicecatalog_budget_resource_association.this["portfolio-us-west-2"].region == "us-west-2",
      aws_servicecatalog_budget_resource_association.this["portfolio-us-west-2"].resource_id == "port-abcdefghijklm",
    ])
    error_message = "The same resource must be associated once per region."
  }
}

run "duplicate_service_catalog_associations" {
  command = plan
  variables {
    service_catalog_associations = [
      {
        name     = "portfolio"
        region   = "us-east-1"
        resource = "port-abcdefghijklm"
      },
      {
        name     = "portfolio-again"
        region   = "us-east-1"
        resource = "port-abcdefghijklm"
      },
    ]
  }
  expect_failures = [var.service_catalog_associations]
}

run "period_start_after_end" {
  command = plan
  variables {
    period = {
      start = "2027-01-01_00:00"
      end   = "2026-01-01_00:00"
    }
  }
  expect_failures = [var.period]
}

run "planned_limits_on_ri_budget" {
  command = plan
  variables {
    type  = "RI_UTILIZATION"
    limit = null
    planned_limits = [
      {
        start  = "2026-01-01_00:00"
        amount = 100
      },
    ]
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
