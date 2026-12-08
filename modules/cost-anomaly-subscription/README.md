# cost-anomaly-subscription

This module creates following resources.

- `aws_ce_anomaly_subscription`

## Notes

- The policy of `sns_topic` must allow `costalerts.amazonaws.com` to publish messages, and the KMS key policy of an encrypted topic must allow it to use the key. See [Creating an Amazon SNS topic for anomaly notifications](https://docs.aws.amazon.com/cost-management/latest/userguide/ad-SNS.html).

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

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_resource_group"></a> [resource\_group](#module\_resource\_group) | tedilabs/misc/aws//modules/resource-group | ~> 0.13.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_ce_anomaly_subscription.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ce_anomaly_subscription) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_frequency"></a> [frequency](#input\_frequency) | (Required) The frequency that anomaly notifications are sent. Valid values are `DAILY`, `WEEKLY`, `IMMEDIATE`. Notifications are sent over email for `DAILY` and `WEEKLY` frequencies, and over Amazon SNS for `IMMEDIATE` frequency. | `string` | n/a | yes |
| <a name="input_monitors"></a> [monitors](#input\_monitors) | (Required) A list of the ARNs of the cost monitors to associate with the alert subscription. The cost monitors must be in the same account as the alert subscription. Up to 502 unique ARNs are allowed. | `list(string)` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the alert subscription. Limited to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`, because it is also used as the value of the `Name` tag. Changing this forces a new alert subscription to be created. | `string` | n/a | yes |
| <a name="input_threshold"></a> [threshold](#input\_threshold) | (Required) The configuration of the threshold for the anomalies to notify. Only the anomalies whose total impact is greater than or equal to the threshold are notified. At least one of `absolute` or `percentage` is required. `threshold` as defined below.<br/>    (Optional) `absolute` - The threshold for the total cost impact of the anomaly in dollars, which is the difference between the actual spend and the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.<br/>    (Optional) `percentage` - The threshold for the total impact percentage of the anomaly, which is the total cost impact as a percentage of the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.<br/>    (Optional) `operator` - The logical operator to combine `absolute` and `percentage` when both are specified. Valid values are `AND`, `OR`. Defaults to `AND`. | <pre>object({<br/>    absolute   = optional(number)<br/>    percentage = optional(number)<br/>    operator   = optional(string, "AND")<br/>  })</pre> | n/a | yes |
| <a name="input_emails"></a> [emails](#input\_emails) | (Optional) A set of email addresses to notify. Required when `frequency` is `DAILY` or `WEEKLY`, and not supported when `frequency` is `IMMEDIATE`. Up to 10 email addresses are allowed. Defaults to `[]`. | `set(string)` | `[]` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_sns_topic"></a> [sns\_topic](#input\_sns\_topic) | (Optional) The ARN of the SNS topic to notify. Required when `frequency` is `IMMEDIATE`, and not supported when `frequency` is `DAILY` or `WEEKLY`. Its policy must allow `costalerts.amazonaws.com` to publish messages. | `string` | `null` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | (Optional) A map of tags to add to all resources. | `map(string)` | `{}` | no |
| <a name="input_telemetry"></a> [telemetry](#input\_telemetry) | (Optional) A configuration to collect telemetry data for the module. This is used to improve the module and its features. To send pseudonyms instead of identifying values such as the hostname and the Git remote, set `pseudonymization_enabled` to `true`. Pseudonyms are not anonymous; to keep data from being sent, disable its collector. The default configuration enables telemetry collection for machine, network, git, github, github actions, HCP Terraform, terraform, and toolchain. You can disable telemetry collection by setting `enabled` to `false`. `telemetry` block as defined below.<br/>    (Optional) `enabled` - Whether to enable telemetry collection. Default is `true`.<br/>    (Optional) `capture_machine` - Whether to capture machine information. Default is `true`.<br/>    (Optional) `capture_network` - Whether to capture network information. Default is `true`.<br/>    (Optional) `capture_git` - Whether to capture git information. Default is `true`.<br/>    (Optional) `capture_github` - Whether to capture GitHub information. Default is `true`.<br/>    (Optional) `capture_github_actions` - Whether to capture GitHub Actions information. Default is `true`.<br/>    (Optional) `capture_hcp_terraform` - Whether to capture HCP Terraform information. Default is `true`.<br/>    (Optional) `capture_terraform` - Whether to capture Terraform information. Default is `true`.<br/>    (Optional) `capture_toolchain` - Whether to capture toolchain information. Default is `true`.<br/>    (Optional) `pseudonymization_enabled` - Whether to enable pseudonymization of the captured data. Default is `false`. | <pre>object({<br/>    enabled = optional(bool, true)<br/><br/>    capture_machine        = optional(bool, true)<br/>    capture_network        = optional(bool, true)<br/>    capture_git            = optional(bool, true)<br/>    capture_github         = optional(bool, true)<br/>    capture_github_actions = optional(bool, true)<br/>    capture_hcp_terraform  = optional(bool, true)<br/>    capture_terraform      = optional(bool, true)<br/>    capture_toolchain      = optional(bool, true)<br/><br/>    pseudonymization_enabled = optional(bool, false)<br/>  })</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | The ARN of the alert subscription. |
| <a name="output_emails"></a> [emails](#output\_emails) | A set of email addresses to notify. |
| <a name="output_frequency"></a> [frequency](#output\_frequency) | The frequency that anomaly notifications are sent. |
| <a name="output_id"></a> [id](#output\_id) | The ID of the alert subscription. Same as `arn`. |
| <a name="output_monitors"></a> [monitors](#output\_monitors) | A list of the ARNs of the cost monitors associated with the alert subscription. |
| <a name="output_name"></a> [name](#output\_name) | The name of the alert subscription. |
| <a name="output_resource_group"></a> [resource\_group](#output\_resource\_group) | The resource group created to manage resources in this module. |
| <a name="output_sns_topic"></a> [sns\_topic](#output\_sns\_topic) | The ARN of the SNS topic to notify. |
| <a name="output_threshold"></a> [threshold](#output\_threshold) | The configuration of the threshold for the anomalies to notify.<br/>    `absolute` - The threshold for the total cost impact of the anomaly in dollars.<br/>    `percentage` - The threshold for the total impact percentage of the anomaly.<br/>    `operator` - The logical operator to combine `absolute` and `percentage` thresholds. `null` if only one of them is specified. |
<!-- END_TF_DOCS -->
