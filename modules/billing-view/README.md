# billing-view

This module creates following resources.

- `aws_billing_view`
- `aws_ram_resource_share` (optional)
- `aws_ram_principal_association` (optional)
- `aws_ram_resource_association` (optional)

## Notes

- A custom billing view can only be created by the management account of an organization. The view is a global resource, so this module has no `region` variable.
- `source_views` defaults to the primary billing view of the current account. The primary billing view is looked up with the `aws_partition` and `aws_caller_identity` data sources. `depends_on` on this module can defer the lookup to apply time, which makes the source views unknown during plan and plans a replacement of the view. Set `source_views` explicitly when `depends_on` is required.
- Changing the set of `source_views` replaces the custom billing view and changes its ARN. The order and the duplicates of `source_views` do not matter. The resource shares of this module follow the new view, but budgets and derived views that use the view, including the ones in other accounts, must be updated with the new ARN.
- The AWS provider reads `source_views` back in the order that AWS returns, and plans a replacement when only the order differs ([hashicorp/terraform-provider-aws#49577](https://github.com/hashicorp/terraform-provider-aws/issues/49577)). This module ignores the changes of the value read back from AWS, and replaces the view through `terraform_data.source_views` only when the set of source views changes. As a result, the source views of an imported custom billing view are not compared with `source_views`. Make sure that they match.
- Destroying or replacing the custom billing view fails while budgets or derived views still use it, because the AWS provider deletes it without the `force` option. Remove the dependent budgets and derived views first.
- The AWS provider does not support cost categories as a filter, although the AWS API does.
- A custom billing view cannot be used for Data Exports. Recipient accounts use it for Cost Explorer and AWS Budgets.
- The resource shares are created in `us-east-1`, because a resource share with global resources can only be created in `us-east-1`. The resource group is also created in `us-east-1`, because a resource group only contains the resources in its own region. The default managed permission `AWSRAMDefaultPermissionBillingView` is named in the AWS Cloud Financial Management blog, not in the AWS RAM reference.
- The resource shares and the resource group support only the `aws` partition. `us-east-1` does not exist in the other partitions such as `aws-cn` and `aws-us-gov`, and the nested `ram-share` module builds the ARN of a permission name in the `aws` partition.
- The default name of the resource group replaces characters outside `[a-zA-Z0-9_.-]` in `name` with `-`. Set `resource_group.name` when two instances would end up with the same name.
- Member accounts can open a shared custom billing view in Cost Explorer only when the management account allows them to access Cost Explorer. An account outside of the organization must accept the resource share invitation.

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
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the custom billing view. The name can be up to 128 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`. | `string` | n/a | yes |
| <a name="input_description"></a> [description](#input\_description) | (Optional) The description of the custom billing view. The description can be up to 1024 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`. Defaults to `Managed by Terraform.`. | `string` | `"Managed by Terraform."` | no |
| <a name="input_filter"></a> [filter](#input\_filter) | (Optional) A configuration to filter the cost management data of the source views that the custom billing view contains. The AWS console allows a single dimension, either `linked_accounts` or `tags`, for each custom billing view. If not provided, the custom billing view contains all cost management data of the source views. `filter` as defined below.<br/>    (Optional) `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains. Up to 200 accounts are allowed.<br/>    (Optional) `tags` - A configuration of the cost allocation tag whose cost management data the custom billing view contains. `tags` as defined below.<br/>      (Required) `key` - The key of the cost allocation tag.<br/>      (Required) `values` - A set of values of the cost allocation tag. At least 1 and up to 200 values are allowed.<br/>    (Optional) `time_range` - A configuration of the time range of the cost management data that the custom billing view contains. `time_range` as defined below.<br/>      (Required) `start` - The inclusive start date of the time range, in RFC 3339 format. (e.g. `2026-01-01T00:00:00Z`)<br/>      (Required) `end` - The inclusive end date of the time range, in RFC 3339 format. (e.g. `2026-12-31T23:59:59Z`) | <pre>object({<br/>    linked_accounts = optional(set(string), [])<br/>    tags = optional(object({<br/>      key    = string<br/>      values = set(string)<br/>    }))<br/>    time_range = optional(object({<br/>      start = string<br/>      end   = string<br/>    }))<br/>  })</pre> | `{}` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_shares"></a> [shares](#input\_shares) | (Optional) A list of resource shares via RAM (Resource Access Manager). The resource shares are always created in `us-east-1` region, because a resource share with global resources like the custom billing view can only be created in `us-east-1`. `shares` as defined below.<br/>    (Required) `name` - The name of the resource share. The resource share is named with the prefix `billing.view.<name of the view>.`.<br/>    (Optional) `permissions` - A set of AWS RAM managed permissions to associate with the resource share. Up to 1 permission is allowed, because AWS RAM allows only one permission for each resource type in a resource share. Defaults to `AWSRAMDefaultPermissionBillingView`.<br/>    (Optional) `external_principals_allowed` - Whether to allow principals outside of the AWS Organization to associate with the resource share. An account outside of the AWS Organization must accept the resource share invitation. Defaults to `false`.<br/>    (Optional) `principals` - A set of principals to associate with the resource share. Each principal is an AWS account ID, an AWS Organizations organization ARN, or an AWS Organizations organizational unit ARN. IAM users, IAM roles and service principals are not supported. Defaults to `[]`.<br/>    (Optional) `tags` - A map of tags to add to the resource share. Defaults to `{}`. | <pre>list(object({<br/>    name = string<br/><br/>    permissions = optional(set(string), ["AWSRAMDefaultPermissionBillingView"])<br/><br/>    external_principals_allowed = optional(bool, false)<br/>    principals                  = optional(set(string), [])<br/><br/>    tags = optional(map(string), {})<br/>  }))</pre> | `[]` | no |
| <a name="input_source_views"></a> [source\_views](#input\_source\_views) | (Optional) A list of ARNs of the billing views used as the data source for the custom billing view. A source view can be the primary billing view of the current account, another custom billing view to create a derived view, or a custom billing view shared from another organization to combine the data of multiple organizations. Up to 10 distinct source views are allowed. The order and the duplicates of the ARNs are ignored. Changing the set of source views forces a new custom billing view to be created, which also changes its ARN. Defaults to the primary billing view of the current account. | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the custom billing view. |
| <a name="output_created_at"></a> [created\_at](#output\_created\_at) | The time when the custom billing view was created. |
| <a name="output_description"></a> [description](#output\_description) | The description of the custom billing view. |
| <a name="output_filter"></a> [filter](#output\_filter) | The configuration to filter the cost management data of the source views that the custom billing view contains.<br/>    `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains.<br/>    `tags` - The configuration of the cost allocation tag whose cost management data the custom billing view contains.<br/>      `key` - The key of the cost allocation tag.<br/>      `values` - A set of values of the cost allocation tag.<br/>    `time_range` - The configuration of the time range of the cost management data that the custom billing view contains.<br/>      `start` - The inclusive start date of the time range.<br/>      `end` - The inclusive end date of the time range. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the custom billing view. Same as `arn`, because a billing view is identified by its ARN. |
| <a name="output_name"></a> [name](#output\_name) | The name of the custom billing view. |
| <a name="output_owner_account_id"></a> [owner\_account\_id](#output\_owner\_account\_id) | The ID of the AWS account that owns the custom billing view. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_sharing"></a> [sharing](#output\_sharing) | The configuration for sharing of the custom billing view.<br/>    `status` - An indication of whether the custom billing view is shared with other AWS accounts. Sharing is configured through AWS RAM (Resource Access Manager). Values are `NOT_SHARED` and `SHARED_BY_ME`.<br/>    `shares` - The list of resource shares via RAM (Resource Access Manager). |
| <a name="output_source_views"></a> [source\_views](#output\_source\_views) | A list of ARNs of the billing views used as the data source for the custom billing view. |
| <a name="output_updated_at"></a> [updated\_at](#output\_updated\_at) | The time when the custom billing view was last updated. |
<!-- END_TF_DOCS -->
