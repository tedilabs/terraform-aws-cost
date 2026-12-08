# cost-anomaly-monitor

This module creates following resources.

- `aws_ce_anomaly_monitor`

## Notes

- `AWS_MANAGED` monitors (`DIMENSIONAL` in the API) track up to the top 5,000 values of `dimension` and evaluate each value independently. `CUSTOMER_MANAGED` monitors (`CUSTOM` in the API) track up to 10 member accounts or cost allocation tag values, or 1 cost category value, in aggregate.
- The AWS managed monitor for the `SERVICE` dimension is available in both management and member accounts. The AWS managed monitor for the `LINKED_ACCOUNT` dimension and all customer managed monitors can only be created in the management account. This module does not check the account type.
- A management account can have only one AWS managed monitor in addition to the one for the `SERVICE` dimension, and the `LINKED_ACCOUNT`, `TAG` and `COST_CATEGORY` dimensions share this quota. Creating a monitor for the `LINKED_ACCOUNT` dimension fails if the account already has an AWS managed monitor for one of these dimensions, for example one created in the console.
- AWS managed monitors for the `TAG` and `COST_CATEGORY` dimensions are not supported. AWS requires a monitor specification for those dimensions, but the AWS provider does not allow `monitor_dimension` together with `monitor_specification`.
- Only `name` and `tags` are updated in place. Changing `type`, `dimension` or `specification` replaces the monitor. The new monitor gets a new ARN, so update the alert subscriptions that list the old ARN. A new monitor can take up to 24 hours to begin detecting anomalies. Replacing or destroying a monitor deletes it. AWS keeps the anomaly history of a deleted customer managed monitor, but only the API returns it; the console no longer shows the monitor or its anomalies.
- The AWS provider compares `monitor_specification` with the JSON read back from AWS key by key, including the `null` values, and the set of keys depends on the AWS SDK version of the provider. This module renders the specification with explicit `null` values, ignores the changes of the value read back from AWS, and replaces the monitor through `terraform_data.replace_trigger` when `specification` changes. As a result, the specification of an imported customer managed monitor is not compared with `specification`. Make sure that they match.
- Each account can have only one AWS managed monitor for the `SERVICE` dimension. AWS creates this monitor with a daily email alert subscription for standalone and management accounts that enabled AWS Cost Explorer on or after March 27, 2023, so creating another one fails in those accounts. Import the existing monitor instead of creating a new one, or delete it first. Find its ARN and name with the `aws ce get-anomaly-monitors` command, and set `name` to its current name to avoid renaming it. If the current name is not a valid `name` for this module, set a new one, which renames the monitor in place. Destroying the module deletes the imported monitor as well, even though AWS created it.

  ```tf
  import {
    to = module.aws_services_monitor.aws_ce_anomaly_monitor.this
    id = "arn:aws:ce::123456789012:anomalymonitor/12345678-1234-1234-1234-123456789012"
  }

  module "aws_services_monitor" {
    source  = "tedilabs/cost/aws//modules/cost-anomaly-monitor"
    version = "~> 0.4.0"

    name      = "<name of the existing monitor>"
    type      = "AWS_MANAGED"
    dimension = "SERVICE"
  }
  ```

- The default name of the resource group replaces characters outside `[a-zA-Z0-9_.-]` in `name` with `-`. Set `resource_group.name` when two instances would end up with the same name.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.16 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.12 |
| <a name="requirement_telemetry"></a> [telemetry](#requirement\_telemetry) | >= 0.2.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.12 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_resource_group"></a> [resource\_group](#module\_resource\_group) | tedilabs/misc/aws//modules/resource-group | ~> 0.13.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ce_anomaly_monitor.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_monitor) | resource |
| [terraform_data.replace_trigger](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the cost monitor. Limited to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`. AWS allows up to 1024 characters of any kind in a monitor name, but this module also uses `name` as the value of the `Name` and `module.terraform.io/instance` tags, and AWS limits tag values in this way. | `string` | n/a | yes |
| <a name="input_dimension"></a> [dimension](#input\_dimension) | (Optional) The dimension that the AWS managed monitor analyzes. Only used when `type` is `AWS_MANAGED`. Valid values are `SERVICE`, `LINKED_ACCOUNT`. `SERVICE` tracks all AWS services that the account uses, and `LINKED_ACCOUNT` tracks all member accounts of the organization. `LINKED_ACCOUNT` monitors can only be created in the management account. Changing this forces a new monitor to be created. Defaults to `SERVICE`. | `string` | `"SERVICE"` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_specification"></a> [specification](#input\_specification) | (Optional) The specification of the values that the customer managed monitor tracks in aggregate. Required when `type` is `CUSTOMER_MANAGED`, and not supported when `type` is `AWS_MANAGED`. Configure exactly one of `linked_accounts`, `tags`, `cost_categories`. Customer managed monitors can only be created in the management account. Changing this forces a new monitor to be created. `specification` as defined below.<br/>    (Optional) `linked_accounts` - A set of the member account IDs to track. Up to 10 account IDs are supported.<br/>    (Optional) `tags` - A configuration of the cost allocation tag values to track. `tags` as defined below.<br/>      (Required) `key` - The key of the cost allocation tag. Limited to 1024 characters.<br/>      (Required) `values` - A set of the tag values to track. Each value must not be empty. Up to 10 values are supported.<br/>    (Optional) `cost_categories` - A configuration of the cost category value to track. `cost_categories` as defined below.<br/>      (Required) `key` - The name of the cost category. Limited to 50 characters of Unicode letters, numbers, spaces, underscores (`_`) and hyphens (`-`), and can't begin or end with a space.<br/>      (Required) `values` - A set of the cost category values to track. Each value must not be empty. Only 1 value is supported. | <pre>object({<br/>    linked_accounts = optional(set(string))<br/>    tags = optional(object({<br/>      key    = string<br/>      values = set(string)<br/>    }))<br/>    cost_categories = optional(object({<br/>      key    = string<br/>      values = set(string)<br/>    }))<br/>  })</pre> | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |
| <a name="input_type"></a> [type](#input\_type) | (Optional) The type of the cost monitor. Valid values are `AWS_MANAGED`, `CUSTOMER_MANAGED`. `AWS_MANAGED` monitors automatically track up to the top 5,000 values of `dimension` and evaluate each value independently. `CUSTOMER_MANAGED` monitors track the values selected in `specification` in aggregate. Changing this forces a new monitor to be created. Defaults to `AWS_MANAGED`. | `string` | `"AWS_MANAGED"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the cost monitor. |
| <a name="output_dimension"></a> [dimension](#output\_dimension) | The dimension that the AWS managed monitor analyzes. `null` if `type` is `CUSTOMER_MANAGED`. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the cost monitor. Same as `arn`. |
| <a name="output_name"></a> [name](#output\_name) | The name of the cost monitor. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_specification"></a> [specification](#output\_specification) | The specification of the values that the customer managed monitor tracks in aggregate. `null` if `type` is `AWS_MANAGED`.<br/>    `linked_accounts` - A set of the member account IDs to track.<br/>    `tags` - The configuration of the cost allocation tag values to track.<br/>      `key` - The key of the cost allocation tag.<br/>      `values` - A set of the tag values to track.<br/>    `cost_categories` - The configuration of the cost category value to track.<br/>      `key` - The name of the cost category.<br/>      `values` - A set of the cost category values to track. |
| <a name="output_type"></a> [type](#output\_type) | The type of the cost monitor. |
<!-- END_TF_DOCS -->
