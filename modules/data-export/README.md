# data-export

This module creates following resources.

- `aws_bcmdataexports_export`

## Notes

- The destination S3 bucket must have a bucket policy which allows `bcm-data-exports.amazonaws.com` to put objects before the data export is created. See the [example](../../examples/data-export-cur2).
- The query is built as `SELECT <columns> FROM <table>`. Raw SQL statements, aliases, `WHERE` and `LIMIT` are not supported.
- Changing any argument other than `columns`, `versioning_strategy` and `tags` replaces the data export.
- Set `billing_view` explicitly when you use a module-level `depends_on`. Otherwise, a pending change in the dependencies defers the lookup of the primary billing view and replaces the data export.
- The `COST_OPTIMIZATION_RECOMMENDATIONS` table requires the `AWSServiceRoleForBCMDataExports` service-linked role.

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
| <a name="input_columns"></a> [columns](#input\_columns) | (Required) A list of the column names to select from `table`, in the order of delivery. Column names are case sensitive, for example `line_item_unblended_cost` for `COST_AND_USAGE_REPORT` or `BilledCost` for `FOCUS_1_2_AWS`. Use the dot operator to select an attribute of a MAP or STRUCT column, for example `product.from_location`. | `list(string)` | n/a | yes |
| <a name="input_delivery_s3_bucket"></a> [delivery\_s3\_bucket](#input\_delivery\_s3\_bucket) | (Required) The configuration of the S3 bucket where AWS delivers the data export. `delivery_s3_bucket` as defined below.<br/>    (Required) `name` - The name of the S3 bucket where AWS delivers the data export.<br/>    (Optional) `key_prefix` - The key prefix that AWS adds to the path of the data export when AWS delivers the data export. Defaults to an empty prefix.<br/>    (Required) `region` - The region of the S3 bucket where AWS delivers the data export. | <pre>object({<br/>    name       = string<br/>    key_prefix = optional(string, "")<br/>    region     = string<br/>  })</pre> | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the data export. The name must be unique, is case sensitive, and can have up to 128 characters. Valid characters are `a-z`, `A-Z`, `0-9`, `-` (hyphen), and `_` (underscore). | `string` | n/a | yes |
| <a name="input_table"></a> [table](#input\_table) | (Required) The name of the table to query for the data export. Valid values are `COST_AND_USAGE_REPORT` (CUR 2.0), `FOCUS_1_0_AWS`, `FOCUS_1_2_AWS`, `COST_OPTIMIZATION_RECOMMENDATIONS`, `COST_AND_USAGE_DASHBOARD`, `CARBON_EMISSIONS`. | `string` | n/a | yes |
| <a name="input_billing_view"></a> [billing\_view](#input\_billing\_view) | (Optional) The ARN of the billing view to export the cost and usage data from. Can only be specified when `table` is `COST_AND_USAGE_REPORT`. Custom billing views are not supported. If not provided, the primary billing view of the current account is used. | `string` | `null` | no |
| <a name="input_compression_format"></a> [compression\_format](#input\_compression\_format) | (Optional) The compression format that AWS uses for the data export. Valid values are `ZIP`, `GZIP`, `PARQUET`. Defaults to `GZIP`. | `string` | `"GZIP"` | no |
| <a name="input_cost_optimization_recommendations"></a> [cost\_optimization\_recommendations](#input\_cost\_optimization\_recommendations) | (Optional) The table configurations for the cost optimization recommendations. Only used when `table` is `COST_OPTIMIZATION_RECOMMENDATIONS`. `cost_optimization_recommendations` as defined below.<br/>    (Optional) `all_recommendations_enabled` - Whether to keep all recommendations. If `false`, only the recommendation with the highest savings is kept from any set of recommendations which are incompatible with one another. Defaults to `false`.<br/>    (Optional) `filter` - A JSON string to filter the recommendations before the savings deduplication is applied. It uses the same structure as the `filter` parameter of the Cost Optimization Hub `ListRecommendations` API. Defaults to `{}`. | <pre>object({<br/>    all_recommendations_enabled = optional(bool, false)<br/>    filter                      = optional(string, "{}")<br/>  })</pre> | `{}` | no |
| <a name="input_cur"></a> [cur](#input\_cur) | (Optional) The table configurations for CUR 2.0. Only used when `table` is `COST_AND_USAGE_REPORT`. `cur` as defined below.<br/>    (Optional) `time_granularity` - The frequency on which the cost and usage data are measured and displayed. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`.<br/>    (Optional) `resources_enabled` - Whether to include the cost and usage line items of each resource and the `line_item_resource_id` column. Enabling this can greatly increase the size of the data export. Defaults to `false`.<br/>    (Optional) `split_cost_allocation_data_enabled` - Whether to include split cost allocation data and the `split_line_item_*` columns for shared resources such as Amazon ECS and Amazon EKS. Must be `false` when `billing_view` is not the primary billing view. Defaults to `false`.<br/>    (Optional) `manual_discount_compatibility_enabled` - Whether to show the discounts in the manual discount format instead of the automated format. Only applies to the accounts which are onboarded to the discount automation program. Defaults to `false`.<br/>    (Optional) `capacity_reservation_data_enabled` - Whether to include the capacity reservation data and its columns. Defaults to `false`.<br/>    (Optional) `iam_principal_data_enabled` - Whether to include the IAM principal (caller identity) allocation data for Amazon Bedrock model inference costs and the `line_item_iam_principal` column. Defaults to `false`. | <pre>object({<br/>    time_granularity                      = optional(string, "HOURLY")<br/>    resources_enabled                     = optional(bool, false)<br/>    split_cost_allocation_data_enabled    = optional(bool, false)<br/>    manual_discount_compatibility_enabled = optional(bool, false)<br/>    capacity_reservation_data_enabled     = optional(bool, false)<br/>    iam_principal_data_enabled            = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the data export. Defaults to `Managed by Terraform.`. | `string` | `"Managed by Terraform."` | no |
| <a name="input_focus"></a> [focus](#input\_focus) | (Optional) The table configurations for FOCUS 1.2. Only used when `table` is `FOCUS_1_2_AWS`. `focus` as defined below.<br/>    (Optional) `time_granularity` - The frequency on which the cost and usage data are measured and displayed. Valid values are `HOURLY`, `DAILY`, `MONTHLY`. Defaults to `HOURLY`. | <pre>object({<br/>    time_granularity = optional(string, "HOURLY")<br/>  })</pre> | `{}` | no |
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
| <a name="output_compression_format"></a> [compression\_format](#output\_compression\_format) | The compression format that AWS uses for the data export. |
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
