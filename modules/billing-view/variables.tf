variable "name" {
  description = "(Required) The name of the custom billing view. The name can be up to 128 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[ a-zA-Z0-9_+=.@-]{1,128}$", var.name))
    error_message = "Valid value for `name` is 1 to 128 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`."
  }
}

variable "description" {
  description = "(Optional) The description of the custom billing view. The description can be up to 1024 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`. Defaults to `Managed by Terraform.`."
  type        = string
  default     = "Managed by Terraform."
  nullable    = false

  validation {
    condition = alltrue([
      length(var.description) <= 1024,
      can(regex("^[ a-zA-Z0-9_+=.@-]*$", var.description)),
    ])
    error_message = "Valid value for `description` is up to 1024 characters long, and can contain letters, numbers, spaces and the following characters: `_+=.@-`."
  }
}

variable "source_views" {
  description = "(Optional) A list of ARNs of the billing views used as the data source for the custom billing view. A source view can be the primary billing view of the current account, another custom billing view to create a derived view, or a custom billing view shared from another organization to combine the data of multiple organizations. Up to 10 distinct source views are allowed. The order and the duplicates of the ARNs are ignored. Changing the set of source views forces a new custom billing view to be created, which also changes its ARN. Defaults to the primary billing view of the current account."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = length(distinct(var.source_views)) <= 10
    error_message = "Valid value for `source_views` is a list of up to 10 distinct billing view ARNs."
  }
  validation {
    condition = alltrue([
      for view in var.source_views :
      can(regex("^arn:aws[a-z-]*:billing::[0-9]{12}:billingview/[a-zA-Z0-9/:_+=.@-]{0,75}[a-zA-Z0-9]$", view))
    ])
    error_message = "Valid value for each item of `source_views` is a billing view ARN like `arn:aws:billing::123456789012:billingview/primary`."
  }
}

variable "filter" {
  description = <<EOF
  (Optional) A configuration to filter the cost management data of the source views that the custom billing view contains. The AWS console allows a single dimension, either `linked_accounts` or `tags`, for each custom billing view. If not provided, the custom billing view contains all cost management data of the source views. `filter` as defined below.
    (Optional) `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains. Up to 200 accounts are allowed.
    (Optional) `tags` - A configuration of the cost allocation tag whose cost management data the custom billing view contains. `tags` as defined below.
      (Required) `key` - The key of the cost allocation tag.
      (Required) `values` - A set of values of the cost allocation tag. At least 1 and up to 200 values are allowed.
    (Optional) `time_range` - A configuration of the time range of the cost management data that the custom billing view contains. `time_range` as defined below.
      (Required) `start` - The inclusive start date of the time range, in RFC 3339 format. (e.g. `2026-01-01T00:00:00Z`)
      (Required) `end` - The inclusive end date of the time range, in RFC 3339 format. (e.g. `2026-12-31T23:59:59Z`)
  EOF
  type = object({
    linked_accounts = optional(set(string), [])
    tags = optional(object({
      key    = string
      values = set(string)
    }))
    time_range = optional(object({
      start = string
      end   = string
    }))
  })
  default  = {}
  nullable = false

  validation {
    condition     = length(var.filter.linked_accounts) <= 200
    error_message = "Valid value for `filter.linked_accounts` is a set of up to 200 AWS account IDs."
  }
  validation {
    condition = alltrue([
      for account in var.filter.linked_accounts :
      can(regex("^[0-9]{12}$", account))
    ])
    error_message = "Valid value for each item of `filter.linked_accounts` is a 12-digit AWS account ID."
  }
  validation {
    condition = (var.filter.tags == null
      || try(length(var.filter.tags.values) >= 1 && length(var.filter.tags.values) <= 200, false)
    )
    error_message = "Valid value for `filter.tags.values` is a set of 1 to 200 values."
  }
  validation {
    condition = (var.filter.time_range == null
      || try(timecmp(var.filter.time_range.start, var.filter.time_range.end) <= 0, false)
    )
    error_message = "Valid values for `filter.time_range.start` and `filter.time_range.end` are RFC 3339 timestamps, and `start` must not be later than `end`."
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


###################################################
# Resource Sharing by RAM (Resource Access Manager)
###################################################

variable "shares" {
  description = <<EOF
  (Optional) A list of resource shares via RAM (Resource Access Manager). The resource shares are always created in `us-east-1` region, because a resource share with global resources like the custom billing view can only be created in `us-east-1`. `shares` as defined below.
    (Required) `name` - The name of the resource share. The resource share is named with the prefix `billing.view.<name of the view>.`.
    (Optional) `permissions` - A set of AWS RAM managed permissions to associate with the resource share. Up to 1 permission is allowed, because AWS RAM allows only one permission for each resource type in a resource share. Defaults to `AWSRAMDefaultPermissionBillingView`.
    (Optional) `external_principals_allowed` - Whether to allow principals outside of the AWS Organization to associate with the resource share. An account outside of the AWS Organization must accept the resource share invitation. Defaults to `false`.
    (Optional) `principals` - A set of principals to associate with the resource share. Each principal is an AWS account ID, an AWS Organizations organization ARN, or an AWS Organizations organizational unit ARN. IAM users, IAM roles and service principals are not supported. Defaults to `[]`.
    (Optional) `tags` - A map of tags to add to the resource share. Defaults to `{}`.
  EOF
  type = list(object({
    name = string

    permissions = optional(set(string), ["AWSRAMDefaultPermissionBillingView"])

    external_principals_allowed = optional(bool, false)
    principals                  = optional(set(string), [])

    tags = optional(map(string), {})
  }))
  default  = []
  nullable = false

  validation {
    condition     = alltrue([for share in var.shares : share != null])
    error_message = "Each item of `shares` must not be `null`."
  }
  validation {
    condition = (length(distinct([for share in var.shares : share.name if share != null]))
      == length([for share in var.shares : share if share != null])
    )
    error_message = "Each item of `shares` must have a unique `name`."
  }
  validation {
    condition = alltrue([
      for share in var.shares :
      length(share.permissions) <= 1
      if share != null
    ])
    error_message = "Valid value for `shares[*].permissions` is a set of up to 1 permission, because AWS RAM allows only one permission for each resource type in a resource share."
  }
  validation {
    condition = alltrue(flatten([
      for share in var.shares : [
        for principal in share.principals :
        can(regex("^([0-9]{12}|arn:aws[a-z-]*:organizations::[0-9]{12}:(organization/o-[a-z0-9]+|ou/o-[a-z0-9]+/ou-[a-z0-9]+-[a-z0-9]+))$", principal))
      ]
      if share != null
    ]))
    error_message = "Valid value for each item of `shares[*].principals` is an AWS account ID, an AWS Organizations organization ARN, or an AWS Organizations organizational unit ARN."
  }
}
