# billing-view

This module creates following resources.

- `aws_billing_view`
- `aws_ram_resource_share` (optional)
- `aws_ram_principal_association` (optional)
- `aws_ram_resource_association` (optional)

## Notes

- A custom billing view can only be created by the management account of an organization.
- Changing the set of `source_views` replaces the view and changes its ARN. Destroying or replacing the view fails while budgets or derived views still use it.
- Set `source_views` explicitly when you use a module-level `depends_on`. Otherwise, the deferred lookup of the primary billing view replaces the view.
- The resource shares and the resource group are created in `us-east-1`, where a resource share with global resources must be created.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.16 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.34 |
| <a name="requirement_telemetry"></a> [telemetry](#requirement\_telemetry) | >= 0.2.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.34 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_resource_group"></a> [resource\_group](#module\_resource\_group) | tedilabs/misc/aws//modules/resource-group | ~> 0.13.0 |
| <a name="module_share"></a> [share](#module\_share) | tedilabs/organization/aws//modules/ram-share | ~> 0.9.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_billing_view.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/billing_view) | resource |
| [terraform_data.source_views](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [aws_caller_identity.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the custom billing view. Limited to 128 characters of letters, numbers, spaces and `_+=.@-`. | `string` | n/a | yes |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the custom billing view. Limited to 1024 characters of letters, numbers, spaces and `_+=.@-`. Defaults to `Managed by Terraform.`. | `string` | `"Managed by Terraform."` | no |
| <a name="input_filter"></a> [filter](#input\_filter) | (Optional) A configuration to filter the cost management data of the source views that the custom billing view contains. If not provided, the custom billing view contains all cost management data of the source views. `filter` as defined below.<br/>    (Optional) `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains. Up to 200 accounts are allowed. Defaults to `[]`.<br/>    (Optional) `tags` - A configuration of the cost allocation tag whose cost management data the custom billing view contains. `tags` as defined below.<br/>      (Required) `key` - The key of the cost allocation tag.<br/>      (Required) `values` - A set of values of the cost allocation tag. Up to 200 values are allowed.<br/>    (Optional) `time_range` - A configuration of the time range of the cost management data that the custom billing view contains. `time_range` as defined below.<br/>      (Required) `start` - The inclusive start date of the time range, in RFC 3339 format, for example `2026-01-01T00:00:00Z`.<br/>      (Required) `end` - The inclusive end date of the time range, in RFC 3339 format, for example `2026-12-31T23:59:59Z`. | <pre>object({<br/>    linked_accounts = optional(set(string), [])<br/>    tags = optional(object({<br/>      key    = string<br/>      values = set(string)<br/>    }))<br/>    time_range = optional(object({<br/>      start = string<br/>      end   = string<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_shares"></a> [shares](#input\_shares) | (Optional) A list of resource shares via RAM (Resource Access Manager). `shares` as defined below.<br/>    (Required) `name` - The name of the resource share. The resource share is named `billing.view.<name of the view>.<name>`.<br/>    (Optional) `permissions` - A set of AWS RAM managed permissions to associate with the resource share. Up to 1 permission is allowed. Defaults to `AWSRAMDefaultPermissionBillingView`.<br/>    (Optional) `external_principals_allowed` - Whether to allow principals outside of the AWS Organization to associate with the resource share. Defaults to `false`.<br/>    (Optional) `principals` - A set of principals to associate with the resource share. Each principal is an AWS account ID, an AWS Organizations organization ARN, or an AWS Organizations organizational unit ARN. Defaults to `[]`.<br/>    (Optional) `tags` - A map of tags to add to the resource share. Defaults to `{}`. | <pre>list(object({<br/>    name = string<br/><br/>    permissions = optional(set(string), ["AWSRAMDefaultPermissionBillingView"])<br/><br/>    external_principals_allowed = optional(bool, false)<br/>    principals                  = optional(set(string), [])<br/><br/>    tags = optional(map(string), {})<br/>  }))</pre> | `[]` | no |
| <a name="input_source_views"></a> [source\_views](#input\_source\_views) | (Optional) A list of ARNs of the billing views to use as the data source of the custom billing view, such as the primary billing view, another custom billing view, or a custom billing view shared from another organization. Up to 10 views are allowed. The order and the duplicates are ignored. Changing the set of source views forces a new custom billing view to be created. Defaults to the primary billing view of the current account. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the custom billing view. |
| <a name="output_created_at"></a> [created\_at](#output\_created\_at) | The time when the custom billing view was created. |
| <a name="output_description"></a> [description](#output\_description) | The description of the custom billing view. |
| <a name="output_filter"></a> [filter](#output\_filter) | The configuration to filter the cost management data of the source views that the custom billing view contains.<br/>    `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains.<br/>    `tags` - The configuration of the cost allocation tag whose cost management data the custom billing view contains.<br/>      `key` - The key of the cost allocation tag.<br/>      `values` - A set of values of the cost allocation tag.<br/>    `time_range` - The configuration of the time range of the cost management data that the custom billing view contains.<br/>      `start` - The inclusive start date of the time range.<br/>      `end` - The inclusive end date of the time range. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the custom billing view. Same as `arn`. |
| <a name="output_name"></a> [name](#output\_name) | The name of the custom billing view. |
| <a name="output_owner_account_id"></a> [owner\_account\_id](#output\_owner\_account\_id) | The ID of the AWS account that owns the custom billing view. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_sharing"></a> [sharing](#output\_sharing) | The configuration for sharing of the custom billing view.<br/>    `status` - An indication of whether the custom billing view is shared with other AWS accounts. Sharing is configured through AWS Resource Access Manager (AWS RAM). Values are `NOT_SHARED` or `SHARED_BY_ME`.<br/>    `shares` - The list of resource shares via RAM (Resource Access Manager). |
| <a name="output_source_views"></a> [source\_views](#output\_source\_views) | A list of ARNs of the billing views used as the data source for the custom billing view. |
| <a name="output_updated_at"></a> [updated\_at](#output\_updated\_at) | The time when the custom billing view was last updated. |
<!-- END_TF_DOCS -->
