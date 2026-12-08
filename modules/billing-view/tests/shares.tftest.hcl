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
  name = "Shares Test"
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "no_shares" {
  command = plan
  assert {
    condition     = length(module.share) == 0 && output.sharing.status == "NOT_SHARED"
    error_message = "Without `shares`, no resource share must be created."
  }
}

run "shares" {
  command = plan
  variables {
    shares = [
      {
        name       = "finops"
        principals = ["111111111111"]
      },
      {
        name                        = "partner"
        external_principals_allowed = true
        principals                  = ["222222222222"]
      },
    ]
  }
  assert {
    condition     = keys(module.share) == ["finops", "partner"]
    error_message = "Each item of `shares` must create one resource share keyed by its `name`."
  }
  assert {
    condition     = alltrue([for share in module.share : share.region == "us-east-1"])
    error_message = "Every resource share must be created in `us-east-1`."
  }
  assert {
    condition     = module.share["finops"].name == "billing.view.Shares-Test.finops"
    error_message = "The resource share must be named with the sanitized prefix `billing.view.<name of the view>.`."
  }
  assert {
    condition     = toset(module.share["finops"].permissions) == toset(["arn:aws:ram::aws:permission/AWSRAMDefaultPermissionBillingView"])
    error_message = "The resource share must default to `AWSRAMDefaultPermissionBillingView`."
  }
  assert {
    condition = (module.share["finops"].principals == toset(["111111111111"])
      && module.share["finops"].external_principals_allowed == false
      && module.share["partner"].external_principals_allowed == true
    )
    error_message = "The principals and `external_principals_allowed` of each share must be passed unchanged."
  }
  assert {
    condition     = output.sharing.status == "SHARED_BY_ME"
    error_message = "With `shares`, the sharing status must be `SHARED_BY_ME`."
  }
}

run "duplicate_share_names" {
  command = plan
  variables {
    shares = [
      { name = "finops" },
      { name = "finops" },
    ]
  }
  expect_failures = [var.shares]
}

run "multiple_permissions" {
  command = plan
  variables {
    shares = [
      {
        name = "finops"
        permissions = [
          "AWSRAMDefaultPermissionBillingView",
          "arn:aws:ram::123456789012:permission/CustomBillingViewPermission",
        ]
      },
    ]
  }
  expect_failures = [var.shares]
}

run "invalid_principal" {
  command = plan
  variables {
    shares = [
      {
        name       = "finops"
        principals = ["arn:aws:iam::111111111111:role/finops"]
      },
    ]
  }
  expect_failures = [var.shares]
}
