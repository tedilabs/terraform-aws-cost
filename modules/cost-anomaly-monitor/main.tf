locals {
  metadata = {
    package = "terraform-aws-cost"
    version = trimspace(file("${path.module}/../../VERSION"))
    module  = basename(path.module)
    name    = var.name
  }
  module_tags = var.module_tags_enabled ? {
    "module.terraform.io/package"   = local.metadata.package
    "module.terraform.io/version"   = local.metadata.version
    "module.terraform.io/name"      = local.metadata.module
    "module.terraform.io/full-name" = "${local.metadata.package}/${local.metadata.module}"
    "module.terraform.io/instance"  = local.metadata.name
  } : {}
}

locals {
  types = {
    "AWS_MANAGED"      = "DIMENSIONAL"
    "CUSTOMER_MANAGED" = "CUSTOM"
  }

  # INFO: Keep the rendered JSON byte-stable. It triggers the replacement of the monitor.
  specification = (var.specification != null
    ? {
      And = null
      CostCategories = (var.specification.cost_categories != null
        ? {
          Key          = var.specification.cost_categories.key
          MatchOptions = null
          Values       = var.specification.cost_categories.values
        }
        : null
      )
      Dimensions = (var.specification.linked_accounts != null
        ? {
          Key          = "LINKED_ACCOUNT"
          MatchOptions = null
          Values       = var.specification.linked_accounts
        }
        : null
      )
      Not = null
      Or  = null
      Tags = (var.specification.tags != null
        ? {
          Key          = var.specification.tags.key
          MatchOptions = null
          Values       = var.specification.tags.values
        }
        : null
      )
    }
    : null
  )
  monitor_specification = (local.specification != null
    ? jsonencode(local.specification)
    : null
  )
}

resource "terraform_data" "replace_trigger" {
  input = local.monitor_specification
}


###################################################
# Cost Monitor for Cost Anomaly Detection
###################################################

resource "aws_ce_anomaly_monitor" "this" {
  name = var.name

  monitor_type          = local.types[var.type]
  monitor_dimension     = var.type == "AWS_MANAGED" ? var.dimension : null
  monitor_specification = local.monitor_specification

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )

  lifecycle {
    ignore_changes = [
      monitor_specification,
    ]
    replace_triggered_by = [
      terraform_data.replace_trigger,
    ]
  }
}
