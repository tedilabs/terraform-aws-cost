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

  # INFO: The rendered JSON has the keys of the AWS SDK `Expression` struct that
  # the AWS provider reads back as of v6.68.0, with explicit `null` values for
  # the unset ones. It is also the input of `terraform_data.replace_trigger`, so
  # it must stay byte-stable across module releases for the same `specification`.
  # Otherwise, upgrading the module replaces every customer managed monitor. Do
  # not add the keys that newer AWS SDK versions read back (e.g.
  # `ProductAttributes`). `ignore_changes` already absorbs the differences in the
  # value read back from AWS.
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


###################################################
# Anomaly Monitor
###################################################

# INFO: The monitor ignores the changes of `monitor_specification` read back from
# AWS. Replace the monitor with this resource when the rendered specification changes.
resource "terraform_data" "replace_trigger" {
  input = local.monitor_specification
}

# INFO: AWS managed monitors for `TAG` and `COST_CATEGORY` dimensions are not
# supported. They require both `monitor_dimension` and `monitor_specification`,
# which conflict with each other in the AWS provider.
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
    # INFO: The AWS provider compares `monitor_specification` with the JSON read
    # back from AWS key by key, and the set of keys grows with the AWS SDK (e.g.
    # `ProductAttributes`). Any difference would force a new monitor on every plan.
    ignore_changes = [
      monitor_specification,
    ]
    replace_triggered_by = [
      terraform_data.replace_trigger,
    ]
  }
}
