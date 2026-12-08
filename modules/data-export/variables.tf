variable "name" {
  description = "(Required) The name of the data export. The name must be unique, is case sensitive, and can have up to 128 characters. Valid characters are `a-z`, `A-Z`, `0-9`, `-` (hyphen), and `_` (underscore)."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9A-Za-z_-]{1,128}$", var.name))
    error_message = "Valid value for `name` is a string of up to 128 characters which consists of `a-z`, `A-Z`, `0-9`, `-` (hyphen), and `_` (underscore)."
  }
}

variable "description" {
  description = "(Optional) The description of the data export. Defaults to `Managed by Terraform.`."
  type        = string
  default     = "Managed by Terraform."
  nullable    = false

  validation {
    condition     = length(var.description) <= 1024
    error_message = "Valid value for `description` is a string of up to 1024 characters."
  }
}

variable "table" {
  description = "(Required) The name of the table to query for the data export. Valid values are `COST_AND_USAGE_REPORT` (CUR 2.0), `FOCUS_1_0_AWS` (FOCUS 1.0 with AWS columns), `FOCUS_1_2_AWS` (FOCUS 1.2 with AWS columns), `COST_OPTIMIZATION_RECOMMENDATIONS` (Cost optimization recommendations from Cost Optimization Hub), `COST_AND_USAGE_DASHBOARD` (Cost and usage dashboard), `CARBON_EMISSIONS` (Carbon emissions)."
  type        = string
  nullable    = false

  validation {
    condition     = contains(["COST_AND_USAGE_REPORT", "FOCUS_1_0_AWS", "FOCUS_1_2_AWS", "COST_OPTIMIZATION_RECOMMENDATIONS", "COST_AND_USAGE_DASHBOARD", "CARBON_EMISSIONS"], var.table)
    error_message = "Valid values for `table` are `COST_AND_USAGE_REPORT`, `FOCUS_1_0_AWS`, `FOCUS_1_2_AWS`, `COST_OPTIMIZATION_RECOMMENDATIONS`, `COST_AND_USAGE_DASHBOARD`, `CARBON_EMISSIONS`."
  }
}

variable "columns" {
  description = "(Required) A list of the column names to select from the table. The query of the data export is built as `SELECT <columns> FROM <table>`, and the columns are delivered in the given order. Column names are case sensitive and must exist in the table, for example `line_item_unblended_cost` for `COST_AND_USAGE_REPORT` or `BilledCost` for `FOCUS_1_2_AWS`. To select one attribute of a MAP or STRUCT column as a separate column, use the dot operator, for example `product.from_location`. AWS names the delivered column after the attribute (`from_location`). Aliases (`AS`), `WHERE` and `LIMIT` are not supported. Each column must be unique. See the Data Exports table dictionary for the columns of each table."
  type        = list(string)
  nullable    = false

  validation {
    condition     = length(var.columns) > 0
    error_message = "`columns` must have at least one column name."
  }
  validation {
    condition = alltrue([
      for column in var.columns :
      can(regex("^[A-Za-z0-9_]+(\\.[A-Za-z0-9_]+)?$", column))
    ])
    error_message = "Valid value for each value of `columns` is a column name which consists of `a-z`, `A-Z`, `0-9`, and `_` (underscore), optionally followed by `.` (dot) and the name of an attribute which consists of the same characters."
  }
  validation {
    condition     = length(distinct(var.columns)) == length(var.columns)
    error_message = "Each value of `columns` must be unique."
  }
}

variable "billing_view" {
  description = "(Optional) The ARN of the billing view to export the cost and usage data from. Can only be specified when `table` is `COST_AND_USAGE_REPORT`. The primary billing view and AWS managed billing views (billing group or billing transfer views) are supported, but custom billing views are not. If not provided, the primary billing view of the current account (`arn:<partition>:billing::<account-id>:billingview/primary`) is used."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.billing_view == null || can(regex("^arn:aws[a-z-]*:billing::[0-9]{12}:billingview/[a-zA-Z0-9/:_+=.@-]{0,75}[a-zA-Z0-9]$", var.billing_view))
    error_message = "Valid value for `billing_view` is the ARN of a billing view."
  }
  validation {
    condition     = var.billing_view == null || !strcontains(var.billing_view, ":billingview/custom-")
    error_message = "Custom billing views are not supported for data exports. Use the primary billing view or an AWS managed billing view for `billing_view`."
  }
  validation {
    condition     = var.billing_view == null || var.table == "COST_AND_USAGE_REPORT"
    error_message = "`billing_view` can only be specified when `table` is `COST_AND_USAGE_REPORT`."
  }
}

variable "cur" {
  description = <<EOF
  (Optional) The table configurations for the CUR 2.0 (`COST_AND_USAGE_REPORT`) table. Only used when `table` is `COST_AND_USAGE_REPORT`. `cur` as defined below.
    (Optional) `time_granularity` - The time granularity of the cost and usage line items. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`.
    (Optional) `resources_enabled` - Whether to include the cost and usage line items of each resource and the `line_item_resource_id` column. Enabling this can greatly increase the size of the data export. Defaults to `false`.
    (Optional) `split_cost_allocation_data_enabled` - Whether to include split cost allocation data and the `split_line_item_*` columns for shared resources such as Amazon ECS and Amazon EKS. Must be `false` when `billing_view` is not the primary billing view. Defaults to `false`.
    (Optional) `manual_discount_compatibility_enabled` - Whether to show the discounts in the manual discount format instead of the automated format. Only applies to the accounts which are onboarded to the discount automation program. Defaults to `false`.
    (Optional) `capacity_reservation_data_enabled` - Whether to include the capacity reservation data and its columns. Defaults to `false`.
    (Optional) `iam_principal_data_enabled` - Whether to include the IAM principal (caller identity) allocation data for Amazon Bedrock model inference costs and the `line_item_iam_principal` column. Defaults to `false`.
  EOF
  type = object({
    time_granularity                      = optional(string, "HOURLY")
    resources_enabled                     = optional(bool, false)
    split_cost_allocation_data_enabled    = optional(bool, false)
    manual_discount_compatibility_enabled = optional(bool, false)
    capacity_reservation_data_enabled     = optional(bool, false)
    iam_principal_data_enabled            = optional(bool, false)
  })
  default  = {}
  nullable = false

  validation {
    condition     = contains(["HOURLY", "DAILY", "MONTHLY"], var.cur.time_granularity)
    error_message = "Valid values for `cur.time_granularity` are `HOURLY`, `DAILY`, `MONTHLY`."
  }
  validation {
    condition = (var.table != "COST_AND_USAGE_REPORT"
      || var.billing_view == null
      || endswith(var.billing_view, ":billingview/primary")
      || !var.cur.split_cost_allocation_data_enabled
    )
    error_message = "`cur.split_cost_allocation_data_enabled` must be `false` when `billing_view` is a billing group or billing transfer view."
  }
}

variable "focus" {
  description = <<EOF
  (Optional) The table configurations for the FOCUS 1.2 with AWS columns (`FOCUS_1_2_AWS`) table. Only used when `table` is `FOCUS_1_2_AWS`. The FOCUS 1.0 with AWS columns (`FOCUS_1_0_AWS`) table has no table configurations. `focus` as defined below.
    (Optional) `time_granularity` - The time granularity of the cost and usage line items. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`.
  EOF
  type = object({
    time_granularity = optional(string, "HOURLY")
  })
  default  = {}
  nullable = false

  validation {
    condition     = contains(["HOURLY", "DAILY", "MONTHLY"], var.focus.time_granularity)
    error_message = "Valid values for `focus.time_granularity` are `HOURLY`, `DAILY`, `MONTHLY`."
  }
}

variable "cost_optimization_recommendations" {
  description = <<EOF
  (Optional) The table configurations for the cost optimization recommendations (`COST_OPTIMIZATION_RECOMMENDATIONS`) table. Only used when `table` is `COST_OPTIMIZATION_RECOMMENDATIONS`. `cost_optimization_recommendations` as defined below.
    (Optional) `all_recommendations_enabled` - Whether to keep all recommendations. If `false`, only the recommendation with the highest savings is kept from any set of recommendations which are incompatible with one another. Defaults to `false`.
    (Optional) `filter` - A JSON string to filter the recommendations before the savings deduplication is applied. It uses the same structure as the `filter` parameter of the Cost Optimization Hub `ListRecommendations` API. Defaults to `{}`.
  EOF
  type = object({
    all_recommendations_enabled = optional(bool, false)
    filter                      = optional(string, "{}")
  })
  default  = {}
  nullable = false

  validation {
    condition     = can(keys(jsondecode(var.cost_optimization_recommendations.filter)))
    error_message = "The value of `cost_optimization_recommendations.filter` must be a valid JSON object string."
  }
}

variable "delivery_s3_bucket" {
  description = <<EOF
  (Required) The configuration of the S3 bucket where AWS delivers the data export. `delivery_s3_bucket` as defined below.
    (Required) `name` - The name of the S3 bucket where AWS delivers the data export.
    (Optional) `key_prefix` - The key prefix that AWS adds to the path of the data export when AWS delivers the data export. Defaults to `""`.
    (Required) `region` - The region of the S3 bucket where AWS delivers the data export.
  EOF
  type = object({
    name       = string
    key_prefix = optional(string, "")
    region     = string
  })
  nullable = false

  validation {
    condition     = var.delivery_s3_bucket.name != null && var.delivery_s3_bucket.name != ""
    error_message = "`delivery_s3_bucket.name` must not be empty."
  }
  validation {
    condition     = var.delivery_s3_bucket.region != null && var.delivery_s3_bucket.region != ""
    error_message = "`delivery_s3_bucket.region` must not be empty."
  }
}

variable "compression_format" {
  description = "(Optional) The compression type and file format of the data export. Valid values are `GZIP` (gzip compressed text/csv), `ZIP` (zip compressed text/csv), `PARQUET` (Parquet). Defaults to `GZIP`."
  type        = string
  default     = "GZIP"
  nullable    = false

  validation {
    condition     = contains(["GZIP", "ZIP", "PARQUET"], var.compression_format)
    error_message = "Valid values for `compression_format` are `GZIP`, `ZIP`, `PARQUET`."
  }
}

variable "versioning_strategy" {
  description = "(Optional) Whether AWS overwrites the previous version of the data export or delivers the data export in addition to the previous versions. Valid values are `CREATE_NEW_REPORT`, `OVERWRITE_REPORT`. Defaults to `OVERWRITE_REPORT`."
  type        = string
  default     = "OVERWRITE_REPORT"
  nullable    = false

  validation {
    condition     = contains(["CREATE_NEW_REPORT", "OVERWRITE_REPORT"], var.versioning_strategy)
    error_message = "Valid values for `versioning_strategy` are `CREATE_NEW_REPORT`, `OVERWRITE_REPORT`."
  }
}

variable "tags" {
  description = "(Optional) A map of tags to add to all resources."
  type        = map(string)
  default     = {}
  nullable    = false
}

variable "module_tags_enabled" {
  description = "(Optional) Whether to create AWS Resource Tags for the module information."
  type        = bool
  default     = true
  nullable    = false
}


###################################################
# Resource Group
###################################################

variable "resource_group" {
  description = <<EOF
  (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.
    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.
    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.
    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`.
  EOF
  type = object({
    enabled     = optional(bool, true)
    name        = optional(string, "")
    description = optional(string, "Managed by Terraform.")
  })
  default  = {}
  nullable = false
}
