variable "name" {
  description = "(Required) The name of the cost monitor. Limited to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`. AWS allows up to 1024 characters of any kind in a monitor name, but this module also uses `name` as the value of the `Name` and `module.terraform.io/instance` tags, and AWS limits tag values in this way."
  type        = string
  nullable    = false

  validation {
    condition     = length(var.name) <= 256 && can(regex("^[\\p{L}\\p{Z}\\p{N}_.:/=+\\-@]+$", var.name))
    error_message = "Valid value for `name` is 1 to 256 characters of Unicode letters, numbers, spaces and `_.:/=+-@`, because `name` is also used as the value of the `Name` tag."
  }
}

variable "type" {
  description = "(Optional) The type of the cost monitor. Valid values are `AWS_MANAGED`, `CUSTOMER_MANAGED`. `AWS_MANAGED` monitors automatically track up to the top 5,000 values of `dimension` and evaluate each value independently. `CUSTOMER_MANAGED` monitors track the values selected in `specification` in aggregate. Changing this forces a new monitor to be created. Defaults to `AWS_MANAGED`."
  type        = string
  default     = "AWS_MANAGED"
  nullable    = false

  validation {
    condition     = contains(["AWS_MANAGED", "CUSTOMER_MANAGED"], var.type)
    error_message = "Valid values for `type` are `AWS_MANAGED`, `CUSTOMER_MANAGED`."
  }
}

variable "dimension" {
  description = "(Optional) The dimension that the AWS managed monitor analyzes. Only used when `type` is `AWS_MANAGED`. Valid values are `SERVICE`, `LINKED_ACCOUNT`. `SERVICE` tracks all AWS services that the account uses, and `LINKED_ACCOUNT` tracks all member accounts of the organization. `LINKED_ACCOUNT` monitors can only be created in the management account. Changing this forces a new monitor to be created. Defaults to `SERVICE`."
  type        = string
  default     = "SERVICE"
  nullable    = false

  validation {
    condition     = contains(["SERVICE", "LINKED_ACCOUNT"], var.dimension)
    error_message = "Valid values for `dimension` are `SERVICE`, `LINKED_ACCOUNT`."
  }
}

variable "specification" {
  description = <<EOF
  (Optional) The specification of the values that the customer managed monitor tracks in aggregate. Required when `type` is `CUSTOMER_MANAGED`, and not supported when `type` is `AWS_MANAGED`. Configure exactly one of `linked_accounts`, `tags`, `cost_categories`. Customer managed monitors can only be created in the management account. Changing this forces a new monitor to be created. `specification` as defined below.
    (Optional) `linked_accounts` - A set of the member account IDs to track. Up to 10 account IDs are supported.
    (Optional) `tags` - A configuration of the cost allocation tag values to track. `tags` as defined below.
      (Required) `key` - The key of the cost allocation tag. Limited to 1024 characters.
      (Required) `values` - A set of the tag values to track. Each value must not be empty. Up to 10 values are supported.
    (Optional) `cost_categories` - A configuration of the cost category value to track. `cost_categories` as defined below.
      (Required) `key` - The name of the cost category. Limited to 50 characters of Unicode letters, numbers, spaces, underscores (`_`) and hyphens (`-`), and can't begin or end with a space.
      (Required) `values` - A set of the cost category values to track. Each value must not be empty. Only 1 value is supported.
  EOF
  type = object({
    linked_accounts = optional(set(string))
    tags = optional(object({
      key    = string
      values = set(string)
    }))
    cost_categories = optional(object({
      key    = string
      values = set(string)
    }))
  })
  default  = null
  nullable = true

  validation {
    condition = (var.type == "CUSTOMER_MANAGED"
      ? var.specification != null
      : var.specification == null
    )
    error_message = "`specification` is required when `type` is `CUSTOMER_MANAGED`, and not supported when `type` is `AWS_MANAGED`."
  }
  validation {
    condition = (var.specification != null
      ? length([
        for target in [var.specification.linked_accounts, var.specification.tags, var.specification.cost_categories] :
        target
        if target != null
      ]) == 1
      : true
    )
    error_message = "Exactly one of `linked_accounts`, `tags`, `cost_categories` must be configured in `specification`."
  }
  validation {
    condition = (try(var.specification.linked_accounts, null) != null
      ? alltrue(concat(
        [
          length(var.specification.linked_accounts) >= 1,
          length(var.specification.linked_accounts) <= 10,
        ],
        [
          for account in var.specification.linked_accounts :
          can(regex("^[0-9]{12}$", account))
        ],
      ))
      : true
    )
    error_message = "Valid value for `specification.linked_accounts` is a set of 1 to 10 AWS account IDs."
  }
  validation {
    condition = (try(var.specification.tags, null) != null
      ? try(alltrue([
        length(var.specification.tags.key) >= 1,
        length(var.specification.tags.key) <= 1024,
      ]), false)
      : true
    )
    error_message = "Valid value for `specification.tags.key` is a string of 1 to 1024 characters."
  }
  validation {
    condition = (try(var.specification.tags, null) != null
      ? try(alltrue(concat(
        [
          length(var.specification.tags.values) >= 1,
          length(var.specification.tags.values) <= 10,
        ],
        [
          for value in var.specification.tags.values :
          length(value) >= 1
        ],
      )), false)
      : true
    )
    error_message = "Valid value for `specification.tags.values` is a set of 1 to 10 non-empty tag values."
  }
  validation {
    condition = (try(var.specification.cost_categories, null) != null
      ? try(alltrue([
        length(var.specification.cost_categories.key) <= 50,
        can(regex("^[\\p{L}\\p{N}\\p{Z}_-]+$", var.specification.cost_categories.key)),
        !startswith(var.specification.cost_categories.key, " "),
        !endswith(var.specification.cost_categories.key, " "),
      ]), false)
      : true
    )
    error_message = "Valid value for `specification.cost_categories.key` is up to 50 characters of Unicode letters, numbers, spaces, underscores and hyphens, which does not begin or end with a space."
  }
  validation {
    condition = (try(var.specification.cost_categories, null) != null
      ? try(alltrue(concat(
        [
          length(var.specification.cost_categories.values) == 1,
        ],
        [
          for value in var.specification.cost_categories.values :
          length(value) >= 1
        ],
      )), false)
      : true
    )
    error_message = "Valid value for `specification.cost_categories.values` is a set of exactly 1 non-empty cost category value."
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
