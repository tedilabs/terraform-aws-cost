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

data "aws_partition" "this" {}

data "aws_caller_identity" "this" {}

locals {
  source_views = (length(var.source_views) > 0
    ? sort(distinct(var.source_views))
    : ["arn:${data.aws_partition.this.partition}:billing::${data.aws_caller_identity.this.account_id}:billingview/primary"]
  )

  filter_enabled = anytrue([
    length(var.filter.linked_accounts) > 0,
    var.filter.tags != null,
    var.filter.time_range != null,
  ])
}


###################################################
# Custom Billing View
###################################################

# INFO: The AWS provider reads `source_views` back in the order that AWS
# returns, and replaces the view when only the order differs
# (hashicorp/terraform-provider-aws#49577). The view ignores the changes of
# `source_views`. Replace the view with this resource when the set of source
# views changes.
resource "terraform_data" "source_views" {
  input = local.source_views
}

# INFO: Not supported attributes
# - `timeouts`
resource "aws_billing_view" "this" {
  name        = var.name
  description = var.description

  source_views = local.source_views


  ## Filter
  dynamic "data_filter_expression" {
    for_each = local.filter_enabled ? ["go"] : []

    content {
      dynamic "dimensions" {
        for_each = length(var.filter.linked_accounts) > 0 ? ["go"] : []

        content {
          key    = "LINKED_ACCOUNT"
          values = var.filter.linked_accounts
        }
      }

      dynamic "tags" {
        for_each = var.filter.tags != null ? [var.filter.tags] : []

        content {
          key    = tags.value.key
          values = tags.value.values
        }
      }

      dynamic "time_range" {
        for_each = var.filter.time_range != null ? [var.filter.time_range] : []

        content {
          begin_date_inclusive = time_range.value.start
          end_date_inclusive   = time_range.value.end
        }
      }
    }
  }

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )

  lifecycle {
    ignore_changes = [
      source_views,
    ]
    replace_triggered_by = [
      terraform_data.source_views,
    ]
  }
}
