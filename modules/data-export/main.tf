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
  compression_formats = {
    "GZIP" = {
      format      = "TEXT_OR_CSV"
      compression = "GZIP"
    }
    "ZIP" = {
      format      = "TEXT_OR_CSV"
      compression = "ZIP"
    }
    "PARQUET" = {
      format      = "PARQUET"
      compression = "PARQUET"
    }
  }
}


###################################################
# Billing View
###################################################

# INFO: The primary billing view of the current account is used by default. The
# lookups depend only on `table`, so that their `count` is known during plan even
# when `billing_view` is not. A provided `billing_view` always takes precedence
# over the lookups, so a module-level `depends_on` which defers the lookups does
# not change the billing view.
locals {
  billing_view_lookup_enabled = var.table == "COST_AND_USAGE_REPORT"
}

data "aws_partition" "this" {
  count = local.billing_view_lookup_enabled ? 1 : 0
}

data "aws_caller_identity" "this" {
  count = local.billing_view_lookup_enabled ? 1 : 0
}

locals {
  billing_view = (var.billing_view != null
    ? var.billing_view
    : (local.billing_view_lookup_enabled
      ? "arn:${data.aws_partition.this[0].partition}:billing::${data.aws_caller_identity.this[0].account_id}:billingview/primary"
      : null
    )
  )
}


###################################################
# Data Export
###################################################

# INFO: Table configurations are verified from the Data Exports table dictionary.
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-cur2.html
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-focus-1-0-aws.html
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-focus-1-2-aws.html
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-cor.html
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-cur-dashboard.html
# - https://docs.aws.amazon.com/cur/latest/userguide/table-dictionary-carbon-emissions.html
# `BILLING_VIEW_ARN` of `COST_AND_USAGE_REPORT` is required by the AWS provider in
# addition to the documented configurations.
locals {
  # The query is built only from the validated table name and column names.
  query_statement = "SELECT ${join(", ", var.columns)} FROM ${var.table}"

  # Every configuration of the table is always rendered. `table_configurations`
  # is an Optional+Computed attribute, and any difference forces a new export.
  table_configurations = {
    "COST_AND_USAGE_REPORT" = {
      "TIME_GRANULARITY"                      = var.cur.time_granularity
      "INCLUDE_RESOURCES"                     = var.cur.resources_enabled ? "TRUE" : "FALSE"
      "INCLUDE_SPLIT_COST_ALLOCATION_DATA"    = var.cur.split_cost_allocation_data_enabled ? "TRUE" : "FALSE"
      "INCLUDE_MANUAL_DISCOUNT_COMPATIBILITY" = var.cur.manual_discount_compatibility_enabled ? "TRUE" : "FALSE"
      "INCLUDE_CAPACITY_RESERVATION_DATA"     = var.cur.capacity_reservation_data_enabled ? "TRUE" : "FALSE"
      "INCLUDE_IAM_PRINCIPAL_DATA"            = var.cur.iam_principal_data_enabled ? "TRUE" : "FALSE"
      "BILLING_VIEW_ARN"                      = local.billing_view
    }
    "FOCUS_1_0_AWS" = {}
    "FOCUS_1_2_AWS" = {
      "TIME_GRANULARITY" = var.focus.time_granularity
    }
    "COST_OPTIMIZATION_RECOMMENDATIONS" = {
      "INCLUDE_ALL_RECOMMENDATIONS" = var.cost_optimization_recommendations.all_recommendations_enabled ? "TRUE" : "FALSE"
      "FILTER"                      = jsonencode(jsondecode(var.cost_optimization_recommendations.filter))
    }
    "COST_AND_USAGE_DASHBOARD" = {}
    "CARBON_EMISSIONS"         = {}
  }
}

# INFO: Not supported attributes
# - `export.destination_configurations.s3_destination.s3_output_configurations.output_type` (fixed to `CUSTOM`)
# - `export.refresh_cadence.frequency` (fixed to `SYNCHRONOUS`)
# - `timeouts`
resource "aws_bcmdataexports_export" "this" {
  export {
    name        = var.name
    description = var.description


    ## Content
    data_query {
      query_statement = local.query_statement
      table_configurations = {
        (var.table) = local.table_configurations[var.table]
      }
    }


    ## Delivery Destination
    destination_configurations {
      s3_destination {
        s3_bucket = var.delivery_s3_bucket.name
        s3_prefix = var.delivery_s3_bucket.key_prefix
        s3_region = var.delivery_s3_bucket.region

        s3_output_configurations {
          output_type = "CUSTOM"
          format      = local.compression_formats[var.compression_format].format
          compression = local.compression_formats[var.compression_format].compression
          overwrite   = var.versioning_strategy
        }
      }
    }


    ## Delivery Options
    refresh_cadence {
      frequency = "SYNCHRONOUS"
    }
  }

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )
}
