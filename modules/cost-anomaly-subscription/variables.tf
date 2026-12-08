variable "name" {
  description = "(Required) The name of the alert subscription. Limited to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`, because it is also used as the value of the `Name` tag. Changing this forces a new alert subscription to be created."
  type        = string
  nullable    = false

  validation {
    condition     = length(var.name) <= 256 && can(regex("^[\\p{L}\\p{Z}\\p{N}_.:/=+\\-@]+$", var.name))
    error_message = "Valid value for `name` is a string of 1 to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`."
  }
}

variable "monitors" {
  description = "(Required) A list of the ARNs of the cost monitors to associate with the alert subscription. The cost monitors must be in the same account as the alert subscription. Up to 502 unique ARNs are allowed."
  type        = list(string)
  nullable    = false

  validation {
    condition = alltrue([
      length(var.monitors) >= 1,
      length(var.monitors) <= 502,
      length(distinct(var.monitors)) == length(var.monitors),
    ])
    error_message = "Valid value for `monitors` is a list of 1 to 502 unique ARNs of the cost monitors."
  }
}

variable "frequency" {
  description = "(Required) The frequency that anomaly notifications are sent. Valid values are `DAILY`, `WEEKLY`, `IMMEDIATE`. Notifications are sent over email for `DAILY` and `WEEKLY` frequencies, and over Amazon SNS for `IMMEDIATE` frequency."
  type        = string
  nullable    = false

  validation {
    condition     = contains(["DAILY", "WEEKLY", "IMMEDIATE"], var.frequency)
    error_message = "Valid values for `frequency` are `DAILY`, `WEEKLY`, `IMMEDIATE`."
  }
}

variable "emails" {
  description = "(Optional) A set of email addresses to notify. Required when `frequency` is `DAILY` or `WEEKLY`, and not supported when `frequency` is `IMMEDIATE`. Up to 10 email addresses are allowed. Defaults to `[]`."
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition = alltrue([
      for email in var.emails :
      can(regex("^[^@\\s]+@[^@\\s]+$", email))
    ])
    error_message = "Valid value for each of `emails` is an email address."
  }
  validation {
    condition = (var.frequency == "IMMEDIATE"
      ? length(var.emails) == 0
      : length(var.emails) >= 1 && length(var.emails) <= 10
    )
    error_message = "`emails` should have 1 to 10 email addresses when `frequency` is `DAILY` or `WEEKLY`, and is not supported when `frequency` is `IMMEDIATE`."
  }
}

variable "sns_topic" {
  description = "(Optional) The ARN of the SNS topic to notify. Required when `frequency` is `IMMEDIATE`, and not supported when `frequency` is `DAILY` or `WEEKLY`. Its policy must allow `costalerts.amazonaws.com` to publish messages."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition     = var.sns_topic == null || can(regex("^arn:aws[a-z-]*:sns:[a-z0-9-]+:\\d{12}:[a-zA-Z0-9_-]+(\\.fifo)?$", var.sns_topic))
    error_message = "Valid value for `sns_topic` is an ARN of the SNS topic."
  }
  validation {
    condition = (var.frequency == "IMMEDIATE"
      ? var.sns_topic != null
      : var.sns_topic == null
    )
    error_message = "`sns_topic` is required when `frequency` is `IMMEDIATE`, and not supported when `frequency` is `DAILY` or `WEEKLY`."
  }
}

variable "threshold" {
  description = <<EOF
  (Required) The configuration of the threshold for the anomalies to notify. Only the anomalies whose total impact is greater than or equal to the threshold are notified. At least one of `absolute` or `percentage` is required. `threshold` as defined below.
    (Optional) `absolute` - The threshold for the total cost impact of the anomaly in dollars, which is the difference between the actual spend and the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.
    (Optional) `percentage` - The threshold for the total impact percentage of the anomaly, which is the total cost impact as a percentage of the expected spend. Valid value is a number between `0` and `10000000000` with up to 2 decimal places.
    (Optional) `operator` - The logical operator to combine `absolute` and `percentage` when both are specified. Valid values are `AND`, `OR`. Defaults to `AND`.
  EOF
  type = object({
    absolute   = optional(number)
    percentage = optional(number)
    operator   = optional(string, "AND")
  })
  nullable = false

  validation {
    condition     = var.threshold.absolute != null || var.threshold.percentage != null
    error_message = "At least one of `threshold.absolute` or `threshold.percentage` is required."
  }
  validation {
    condition = alltrue([
      for value in [var.threshold.absolute, var.threshold.percentage] :
      value <= 10000000000 && can(regex("^[0-9]+(\\.[0-9]{1,2})?$", tostring(value)))
      if value != null
    ])
    error_message = "Valid values for `threshold.absolute` and `threshold.percentage` are numbers between `0` and `10000000000` with up to 2 decimal places."
  }
  validation {
    condition     = contains(["AND", "OR"], var.threshold.operator)
    error_message = "Valid values for `threshold.operator` are `AND`, `OR`."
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
