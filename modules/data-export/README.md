# data-export

This module creates following resources.

- `aws_bcmdataexports_export`

## Notes

### S3 Bucket Policy

The destination S3 bucket must have a bucket policy before the data export is created. The policy must allow the `bcm-data-exports.amazonaws.com` service principal to `s3:PutObject` on `arn:<partition>:s3:::<bucket>/*` with the `aws:SourceArn` (`arn:<partition>:bcm-data-exports:us-east-1:<account-id>:export/*`) and `aws:SourceAccount` (`<account-id>`) conditions. This module does not manage the bucket and its policy. See the [example](../../examples/data-export-cur2). This module does not support a bucket owned by another account yet. The AWS provider supports the bucket owner of a data export (`s3_bucket_owner`) from v6.71.0.

### S3 Bucket Region

`delivery_s3_bucket.region` is required, unlike in the `cur-report` module where it defaults to the region of the provider. Changing the region of the bucket replaces the data export, and a default region from the `aws_region` data source would become unknown during plan under a module-level `depends_on` (see Billing View and `depends_on` below), so Terraform would plan to replace the data export.

### Permissions

- Creating a data export of the `COST_AND_USAGE_REPORT` or `COST_AND_USAGE_DASHBOARD` table also requires the `cur:PutReportDefinition` IAM permission.
- Creating a data export of a billing view other than the primary billing view, such as a billing group view for pro forma CUR 2.0, also requires `bcm-data-exports:CreateExport` to be allowed on the ARN of the billing view.
- The `COST_OPTIMIZATION_RECOMMENDATIONS` table requires the `AWSServiceRoleForBCMDataExports` service-linked role, and its recommendations come from Cost Optimization Hub. This module does not create the service-linked role. Create it ahead of the data export, for example with the `aws_iam_service_linked_role` resource for `bcm-data-exports.amazonaws.com`. If the role is created in the same apply, wait for the role to propagate (for example with the `time_sleep` resource), or the creation of the data export fails with `ValidationException: This account is unable to create an export against this Table`.
- The `CARBON_EMISSIONS` table requires the `sustainability:GetCarbonFootprintSummary` IAM permission.

### Columns

This module builds the query of the data export as `SELECT <columns> FROM <table>`, and does not accept a raw SQL statement. Each value of `columns` is a column name, or a column name and the name of one of its attributes joined with `.` (dot) to select an attribute of a MAP or STRUCT column as a separate column, for example `product.from_location`. AWS names the delivered column after the attribute (`from_location`). Aliases (`AS`), `WHERE` and `LIMIT` are not supported. To export an attribute whose name has characters other than `a-z`, `A-Z`, `0-9` and `_`, select the whole MAP or STRUCT column, for example `resource_tags`.

### Table Configurations

This module always sends every table configuration of the chosen table, because AWS can fill in omitted table configurations with default values, and any difference in the table configurations replaces the data export.

- The `FOCUS_1_0_AWS`, `COST_AND_USAGE_DASHBOARD` and `CARBON_EMISSIONS` tables have no table configurations, so this module sends an empty table configuration for them. AWS is known to keep the empty table configuration of `CARBON_EMISSIONS`, but this is not verified for `FOCUS_1_0_AWS` and `COST_AND_USAGE_DASHBOARD`. If AWS adds fixed keys to them, the first apply fails with `Provider produced inconsistent result after apply`, and later plans replace the data export.
- `cost_optimization_recommendations.filter` is sent in a normalized form, `jsonencode(jsondecode(filter))`, so that formatting changes do not replace the data export. The normalization sorts the keys, removes whitespace, rewrites numbers (for example, `1.50` becomes `1.5`), and escapes `&`, `<` and `>` as `\u0026`, `\u003c` and `\u003e`. Only the default `{}` is known to be stored by AWS as sent. If AWS stores a filter in another form, the apply fails and later plans replace the data export in the same way.

### Billing View and `depends_on`

When `table` is `COST_AND_USAGE_REPORT`, this module looks up the partition and the account ID with the `aws_partition` and `aws_caller_identity` data sources, and builds the ARN of the primary billing view from them if `billing_view` is not provided. If you call this module with a module-level `depends_on` and any of the dependencies has pending changes, Terraform defers reading these data sources until apply. Without `billing_view`, the billing view becomes unknown during plan, and Terraform plans to replace the data export. Provide `billing_view` explicitly when you use a module-level `depends_on`, as the example does, or do not use a module-level `depends_on`. A provided `billing_view` always takes precedence over the lookups, and it can also be a value which is known only after apply, such as an attribute of a resource created in the same apply.

Custom billing views are not supported for data exports. When `billing_view` is a billing group or billing transfer view, `cur.split_cost_allocation_data_enabled` must be `false`.

### Replacement

Changing `name`, `description`, `table`, the table configurations (`cur`, `focus`, `cost_optimization_recommendations` and `billing_view`), `delivery_s3_bucket` or `compression_format` replaces the data export. Only `columns`, `versioning_strategy` and tags are updated in place. The new data export has a new ARN, and it can take up to 24 hours for AWS to start delivering it.

Importing an existing data export into this module also replaces it unless its stored table configuration has exactly the keys and values that this module renders. For example, a CUR 2.0 export which was created without `INCLUDE_CAPACITY_RESERVATION_DATA` or `INCLUDE_IAM_PRINCIPAL_DATA` does not have these keys. The other arguments which force replacement, such as `description`, must match as well. Check the export with `aws bcm-data-exports get-export --export-arn <export-arn>` before you import it.

### Quotas

Each account can have up to 5 data exports of the `COST_AND_USAGE_REPORT` table, and up to 2 data exports of each of the other tables.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.16 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.58 |
| <a name="requirement_telemetry"></a> [telemetry](#requirement\_telemetry) | >= 0.2.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.58 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_resource_group"></a> [resource\_group](#module\_resource\_group) | tedilabs/misc/aws//modules/resource-group | ~> 0.13.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_bcmdataexports_export.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/bcmdataexports_export) | resource |
| [aws_caller_identity.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_columns"></a> [columns](#input\_columns) | (Required) A list of the column names to select from the table. The query of the data export is built as `SELECT <columns> FROM <table>`, and the columns are delivered in the given order. Column names are case sensitive and must exist in the table, for example `line_item_unblended_cost` for `COST_AND_USAGE_REPORT` or `BilledCost` for `FOCUS_1_2_AWS`. To select one attribute of a MAP or STRUCT column as a separate column, use the dot operator, for example `product.from_location`. AWS names the delivered column after the attribute (`from_location`). Aliases (`AS`), `WHERE` and `LIMIT` are not supported. Each column must be unique. See the Data Exports table dictionary for the columns of each table. | `list(string)` | n/a | yes |
| <a name="input_delivery_s3_bucket"></a> [delivery\_s3\_bucket](#input\_delivery\_s3\_bucket) | (Required) The configuration of the S3 bucket where AWS delivers the data export. `delivery_s3_bucket` as defined below.<br/>    (Required) `name` - The name of the S3 bucket where AWS delivers the data export.<br/>    (Optional) `key_prefix` - The key prefix that AWS adds to the path of the data export when AWS delivers the data export. Defaults to `""`.<br/>    (Required) `region` - The region of the S3 bucket where AWS delivers the data export. | <pre>object({<br/>    name       = string<br/>    key_prefix = optional(string, "")<br/>    region     = string<br/>  })</pre> | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the data export. The name must be unique, is case sensitive, and can have up to 128 characters. Valid characters are `a-z`, `A-Z`, `0-9`, `-` (hyphen), and `_` (underscore). | `string` | n/a | yes |
| <a name="input_table"></a> [table](#input\_table) | (Required) The name of the table to query for the data export. Valid values are `COST_AND_USAGE_REPORT` (CUR 2.0), `FOCUS_1_0_AWS` (FOCUS 1.0 with AWS columns), `FOCUS_1_2_AWS` (FOCUS 1.2 with AWS columns), `COST_OPTIMIZATION_RECOMMENDATIONS` (Cost optimization recommendations from Cost Optimization Hub), `COST_AND_USAGE_DASHBOARD` (Cost and usage dashboard), `CARBON_EMISSIONS` (Carbon emissions). | `string` | n/a | yes |
| <a name="input_billing_view"></a> [billing\_view](#input\_billing\_view) | (Optional) The ARN of the billing view to export the cost and usage data from. Can only be specified when `table` is `COST_AND_USAGE_REPORT`. The primary billing view and AWS managed billing views (billing group or billing transfer views) are supported, but custom billing views are not. If not provided, the primary billing view of the current account (`arn:<partition>:billing::<account-id>:billingview/primary`) is used. | `string` | `null` | no |
| <a name="input_compression_format"></a> [compression\_format](#input\_compression\_format) | (Optional) The compression type and file format of the data export. Valid values are `GZIP` (gzip compressed text/csv), `ZIP` (zip compressed text/csv), `PARQUET` (Parquet). Defaults to `GZIP`. | `string` | `"GZIP"` | no |
| <a name="input_cost_optimization_recommendations"></a> [cost\_optimization\_recommendations](#input\_cost\_optimization\_recommendations) | (Optional) The table configurations for the cost optimization recommendations (`COST_OPTIMIZATION_RECOMMENDATIONS`) table. Only used when `table` is `COST_OPTIMIZATION_RECOMMENDATIONS`. `cost_optimization_recommendations` as defined below.<br/>    (Optional) `all_recommendations_enabled` - Whether to keep all recommendations. If `false`, only the recommendation with the highest savings is kept from any set of recommendations which are incompatible with one another. Defaults to `false`.<br/>    (Optional) `filter` - A JSON string to filter the recommendations before the savings deduplication is applied. It uses the same structure as the `filter` parameter of the Cost Optimization Hub `ListRecommendations` API. Defaults to `{}`. | <pre>object({<br/>    all_recommendations_enabled = optional(bool, false)<br/>    filter                      = optional(string, "{}")<br/>  })</pre> | `{}` | no |
| <a name="input_cur"></a> [cur](#input\_cur) | (Optional) The table configurations for the CUR 2.0 (`COST_AND_USAGE_REPORT`) table. Only used when `table` is `COST_AND_USAGE_REPORT`. `cur` as defined below.<br/>    (Optional) `time_granularity` - The time granularity of the cost and usage line items. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`.<br/>    (Optional) `resources_enabled` - Whether to include the cost and usage line items of each resource and the `line_item_resource_id` column. Enabling this can greatly increase the size of the data export. Defaults to `false`.<br/>    (Optional) `split_cost_allocation_data_enabled` - Whether to include split cost allocation data and the `split_line_item_*` columns for shared resources such as Amazon ECS and Amazon EKS. Must be `false` when `billing_view` is not the primary billing view. Defaults to `false`.<br/>    (Optional) `manual_discount_compatibility_enabled` - Whether to show the discounts in the manual discount format instead of the automated format. Only applies to the accounts which are onboarded to the discount automation program. Defaults to `false`.<br/>    (Optional) `capacity_reservation_data_enabled` - Whether to include the capacity reservation data and its columns. Defaults to `false`.<br/>    (Optional) `iam_principal_data_enabled` - Whether to include the IAM principal (caller identity) allocation data for Amazon Bedrock model inference costs and the `line_item_iam_principal` column. Defaults to `false`. | <pre>object({<br/>    time_granularity                      = optional(string, "HOURLY")<br/>    resources_enabled                     = optional(bool, false)<br/>    split_cost_allocation_data_enabled    = optional(bool, false)<br/>    manual_discount_compatibility_enabled = optional(bool, false)<br/>    capacity_reservation_data_enabled     = optional(bool, false)<br/>    iam_principal_data_enabled            = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the data export. Defaults to `Managed by Terraform.`. | `string` | `"Managed by Terraform."` | no |
| <a name="input_focus"></a> [focus](#input\_focus) | (Optional) The table configurations for the FOCUS 1.2 with AWS columns (`FOCUS_1_2_AWS`) table. Only used when `table` is `FOCUS_1_2_AWS`. The FOCUS 1.0 with AWS columns (`FOCUS_1_0_AWS`) table has no table configurations. `focus` as defined below.<br/>    (Optional) `time_granularity` - The time granularity of the cost and usage line items. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`. | <pre>object({<br/>    time_granularity = optional(string, "HOURLY")<br/>  })</pre> | `{}` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_versioning_strategy"></a> [versioning\_strategy](#input\_versioning\_strategy) | (Optional) Whether AWS overwrites the previous version of the data export or delivers the data export in addition to the previous versions. Valid values are `CREATE_NEW_REPORT`, `OVERWRITE_REPORT`. Defaults to `OVERWRITE_REPORT`. | `string` | `"OVERWRITE_REPORT"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the data export. |
| <a name="output_billing_view"></a> [billing\_view](#output\_billing\_view) | The ARN of the billing view which the data export is based on. Only set when `table` is `COST_AND_USAGE_REPORT`. |
| <a name="output_columns"></a> [columns](#output\_columns) | The list of the column names which the data export selects from the table. |
| <a name="output_compression_format"></a> [compression\_format](#output\_compression\_format) | The compression type and file format of the data export. |
| <a name="output_delivery_s3_bucket"></a> [delivery\_s3\_bucket](#output\_delivery\_s3\_bucket) | The configuration of the S3 bucket where AWS delivers the data export.<br/>    `name` - The name of the S3 bucket where AWS delivers the data export.<br/>    `key_prefix` - The key prefix that AWS adds to the path of the data export when AWS delivers the data export.<br/>    `region` - The region of the S3 bucket where AWS delivers the data export. |
| <a name="output_description"></a> [description](#output\_description) | The description of the data export. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the data export. Same as `arn`. |
| <a name="output_name"></a> [name](#output\_name) | The name of the data export. |
| <a name="output_query"></a> [query](#output\_query) | The SQL query statement of the data export. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_table"></a> [table](#output\_table) | The name of the table which the data export queries. |
| <a name="output_table_configurations"></a> [table\_configurations](#output\_table\_configurations) | The table configurations of the data export, keyed by the table name. |
| <a name="output_versioning_strategy"></a> [versioning\_strategy](#output\_versioning\_strategy) | Whether AWS overwrites the previous version of the data export or delivers the data export in addition to the previous versions. |
<!-- END_TF_DOCS -->
