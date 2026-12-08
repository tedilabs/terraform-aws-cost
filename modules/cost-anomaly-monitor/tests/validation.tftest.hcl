mock_provider "aws" {}
mock_provider "telemetry" {}

variables {
  name = "validation-test"
  type = "CUSTOMER_MANAGED"
  specification = {
    linked_accounts = ["111111111111"]
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "name_with_allowed_characters" {
  command = plan
  variables {
    name = "팀 Monitor 01_.:/=+-@"
  }
  assert {
    condition     = aws_ce_anomaly_monitor.this.name == var.name && aws_ce_anomaly_monitor.this.tags["Name"] == var.name
    error_message = "Names of Unicode letters, numbers, spaces and `_.:/=+-@` must be accepted and used as the `Name` tag."
  }
}

run "name_with_invalid_character" {
  command = plan
  variables {
    name = "monitor#1"
  }
  expect_failures = [var.name]
}

run "name_too_long" {
  command = plan
  variables {
    name = format("%0257d", 0)
  }
  expect_failures = [var.name]
}

run "specification_missing_for_customer_managed" {
  command = plan
  variables {
    specification = null
  }
  expect_failures = [var.specification]
}

run "specification_with_aws_managed" {
  command = plan
  variables {
    type = "AWS_MANAGED"
  }
  expect_failures = [var.specification]
}

run "specification_without_kind" {
  command = plan
  variables {
    specification = {}
  }
  expect_failures = [var.specification]
}

run "specification_with_two_kinds" {
  command = plan
  variables {
    specification = {
      linked_accounts = ["111111111111"]
      tags = {
        key    = "Team"
        values = ["platform"]
      }
    }
  }
  expect_failures = [var.specification]
}

run "linked_accounts_empty" {
  command = plan
  variables {
    specification = {
      linked_accounts = []
    }
  }
  expect_failures = [var.specification]
}

run "linked_accounts_too_many" {
  command = plan
  variables {
    specification = {
      linked_accounts = [for i in range(11) : format("1000000000%02d", i)]
    }
  }
  expect_failures = [var.specification]
}

run "linked_accounts_invalid_id" {
  command = plan
  variables {
    specification = {
      linked_accounts = ["12345"]
    }
  }
  expect_failures = [var.specification]
}

run "tags_values_too_many" {
  command = plan
  variables {
    specification = {
      tags = {
        key    = "Team"
        values = [for i in range(11) : "team-${i}"]
      }
    }
  }
  expect_failures = [var.specification]
}

run "tags_values_empty_string" {
  command = plan
  variables {
    specification = {
      tags = {
        key    = "Team"
        values = [""]
      }
    }
  }
  expect_failures = [var.specification]
}

run "tags_values_null" {
  command = plan
  variables {
    specification = {
      tags = {
        key    = "Team"
        values = null
      }
    }
  }
  expect_failures = [var.specification]
}

run "cost_categories_two_values" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = "Business Unit"
        values = ["Platform", "Data"]
      }
    }
  }
  expect_failures = [var.specification]
}

run "cost_categories_empty_value" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = "Business Unit"
        values = [""]
      }
    }
  }
  expect_failures = [var.specification]
}

run "cost_categories_values_null" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = "Business Unit"
        values = null
      }
    }
  }
  expect_failures = [var.specification]
}

run "tags_key_empty" {
  command = plan
  variables {
    specification = {
      tags = {
        key    = ""
        values = ["platform"]
      }
    }
  }
  expect_failures = [var.specification]
}

run "cost_categories_key_with_leading_space" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = " Business Unit"
        values = ["Platform"]
      }
    }
  }
  expect_failures = [var.specification]
}

run "cost_categories_key_with_invalid_character" {
  command = plan
  variables {
    specification = {
      cost_categories = {
        key    = "Business/Unit"
        values = ["Platform"]
      }
    }
  }
  expect_failures = [var.specification]
}
