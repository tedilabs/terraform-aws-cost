# cost-anomaly-subscription

This module creates following resources.

- `aws_ce_anomaly_subscription`

## Notes

- AWS sends the notifications of an alert subscription over email for `DAILY` and `WEEKLY` frequencies, and over Amazon SNS for `IMMEDIATE` frequency. This module requires only `emails` for `DAILY` and `WEEKLY` frequencies, and only `sns_topic` for `IMMEDIATE` frequency. To receive both an email summary and individual alerts for the same cost monitors, create two alert subscriptions with this module.
- This module does not create the Amazon SNS topic. The topic policy must allow the `costalerts.amazonaws.com` service principal to publish messages to the topic, and the topic policy should exist before the alert subscription is created (e.g. add it to `depends_on` of this module). Use the `aws:SourceAccount` or `aws:SourceArn` condition to restrict the access to your account or alert subscription. See [Creating an Amazon SNS topic for anomaly notifications](https://docs.aws.amazon.com/cost-management/latest/userguide/ad-SNS.html) for more details.

  ```json
  {
    "Sid": "AWSAnomalyDetectionSNSPublishingPermissions",
    "Effect": "Allow",
    "Principal": {
      "Service": "costalerts.amazonaws.com"
    },
    "Action": "SNS:Publish",
    "Resource": "<sns-topic-arn>",
    "Condition": {
      "StringEquals": {
        "aws:SourceAccount": "<account-id>"
      }
    }
  }
  ```

  If the topic is encrypted with a KMS key (SSE-KMS), the key policy must also allow the `costalerts.amazonaws.com` service principal to use `kms:GenerateDataKey*` and `kms:Decrypt`.

  ```json
  {
    "Effect": "Allow",
    "Principal": {
      "Service": "costalerts.amazonaws.com"
    },
    "Action": [
      "kms:GenerateDataKey*",
      "kms:Decrypt"
    ],
    "Resource": "*",
    "Condition": {
      "StringEquals": {
        "aws:SourceAccount": "<account-id>"
      }
    }
  }
  ```

- Changing `name` forces a new alert subscription to be created, because the AWS provider does not support renaming it in place.
- Cost monitors and alert subscriptions are only accessible in the AWS account that created them. `monitors` must belong to the same AWS account as the alert subscription.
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
| <a name="input_monitors"></a> [monitors](#input\_monitors) | (Required) A list of the ARNs of the cost monitors to associate with the alert subscription. The alert subscription only sends notifications about the anomalies detected by the associated cost monitors. The cost monitors must be in the same AWS account as the alert subscription. Up to 502 cost monitors are allowed, and each ARN must be unique. | `list(string)` | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | (Required) The name of the alert subscription. The name is also used as the value of the `Name` tag, so it can have up to 256 characters of Unicode letters, numbers, spaces, and the following characters: `_.:/=+-@`. Changing the name forces a new alert subscription to be created, because the AWS provider does not support renaming it in place. | `string` | n/a | yes |
| <a name="input_threshold"></a> [threshold](#input\_threshold) | (Required) A configuration of the threshold for the anomalies to notify. Only the anomalies that meet the threshold generate notifications. An anomaly meets `absolute` when its total cost impact is greater than or equal to `absolute`, and meets `percentage` when its total impact percentage is greater than or equal to `percentage`. When both are specified, `operator` decides whether an anomaly must meet both of them or either of them. At least one of `absolute` or `percentage` is required. `threshold` as defined below.<br/>    (Optional) `absolute` - The threshold for the total cost impact of the anomaly in dollars, which is the difference between the actual spend and the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.<br/>    (Optional) `percentage` - The threshold for the total impact percentage of the anomaly, which is the total cost impact as a percentage of the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.<br/>    (Optional) `operator` - The logical operator to combine `absolute` and `percentage` thresholds when both are specified. Valid values are `AND`, `OR`. Defaults to `AND`. | <pre>object({<br/>    absolute   = optional(number)<br/>    percentage = optional(number)<br/>    operator   = optional(string, "AND")<br/>  })</pre> | n/a | yes |
| <a name="input_emails"></a> [emails](#input\_emails) | (Optional) A set of email addresses to notify. Required when `frequency` is `DAILY` or `WEEKLY`, and must be empty when `frequency` is `IMMEDIATE`. Up to 10 email addresses are allowed. Defaults to `[]`. | `set(string)` | `[]` | no |
| <a name="input_module_tags_enabled"></a> [module\_tags\_enabled](#input\_module\_tags\_enabled) | (Optional) Whether to create AWS Resource Tags for the module information. | `bool` | `true` | no |
| <a name="input_resource_group"></a> [resource\_group](#input\_resource\_group) | (Optional) A configuration of Resource Group for this module. `resource_group` as defined below.<br/>    (Optional) `enabled` - Whether to create Resource Group to find and group AWS resources which are created by this module. Defaults to `true`.<br/>    (Optional) `name` - The name of Resource Group. A Resource Group name can have a maximum of 127 characters, including letters, numbers, hyphens, dots, and underscores. The name cannot start with `AWS` or `aws`. If not provided, a name will be generated using the module name and instance name.<br/>    (Optional) `description` - The description of Resource Group. Defaults to `Managed by Terraform.`. | <pre>object({<br/>    enabled     = optional(bool, true)<br/>    name        = optional(string, "")<br/>    description = optional(string, "Managed by Terraform.")<br/>  })</pre> | `{}` | no |
| <a name="input_sns_topic"></a> [sns\_topic](#input\_sns\_topic) | (Optional) The ARN of the Amazon SNS topic to notify. Required when `frequency` is `IMMEDIATE`, and must not be set when `frequency` is `DAILY` or `WEEKLY`. The topic policy must allow the `costalerts.amazonaws.com` service principal to publish messages to the topic. | `string` | `null` | no |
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
| <a name="output_sns_topic"></a> [sns\_topic](#output\_sns\_topic) | The ARN of the Amazon SNS topic to notify. |
| <a name="output_threshold"></a> [threshold](#output\_threshold) | The configuration of the threshold for the anomalies to notify.<br/>    `absolute` - The threshold for the total cost impact of the anomaly in dollars.<br/>    `percentage` - The threshold for the total impact percentage of the anomaly.<br/>    `operator` - The logical operator to combine `absolute` and `percentage` thresholds. `null` if only one of them is specified. |
<!-- END_TF_DOCS -->
