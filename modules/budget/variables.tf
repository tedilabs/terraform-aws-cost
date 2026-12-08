variable "name" {
  description = "(Required) The name of the budget. The name must be unique within an account. Limited to 100 characters of letters, numbers, spaces and `_./=+-@`, without the `/action/` substring. AWS Budgets also allows other characters except `:` and `\\`, but the name is also used as the value of the `Name` tag and the module tags. Changing the name replaces the budget, its actions and its Service Catalog associations."
  type        = string
  nullable    = false

  validation {
    condition = alltrue([
      length(var.name) <= 100,
      can(regex("^[\\p{L}\\p{Z}\\p{N}_.:/=+\\-@]+$", var.name)),
      !strcontains(var.name, ":"),
      !strcontains(var.name, "/action/"),
    ])
    error_message = "Valid value for `name` is a string of 1 to 100 characters of letters, numbers, spaces and `_./=+-@`, which does not contain `/action/`. `name` is also used as the value of the `Name` tag, so it is limited to the characters which are valid in a tag value, without `:` which AWS Budgets does not allow."
  }
}

variable "type" {
  description = <<EOF
  (Optional) The type of the budget. Valid values are `COST`, `USAGE`, `RI_UTILIZATION`, `RI_COVERAGE`, `SAVINGS_PLANS_UTILIZATION`, `SAVINGS_PLANS_COVERAGE`. Defaults to `COST`. Changing the type replaces the budget and its actions.
    `COST` - Tracks the cost against the limit.
    `USAGE` - Tracks the usage against the limit.
    `RI_UTILIZATION` - Tracks the utilization of the Reserved Instances of one service. The limit is always `100` percent.
    `RI_COVERAGE` - Tracks the coverage of the Reserved Instances of one service. The limit is always `100` percent.
    `SAVINGS_PLANS_UTILIZATION` - Tracks the utilization of the Savings Plans. The limit is always `100` percent.
    `SAVINGS_PLANS_COVERAGE` - Tracks the coverage of the Savings Plans. The limit is always `100` percent.
  EOF
  type        = string
  default     = "COST"
  nullable    = false

  validation {
    condition     = contains(["COST", "USAGE", "RI_UTILIZATION", "RI_COVERAGE", "SAVINGS_PLANS_UTILIZATION", "SAVINGS_PLANS_COVERAGE"], var.type)
    error_message = "Valid values for `type` are `COST`, `USAGE`, `RI_UTILIZATION`, `RI_COVERAGE`, `SAVINGS_PLANS_UTILIZATION`, `SAVINGS_PLANS_COVERAGE`."
  }
}

variable "time_unit" {
  description = "(Optional) The length of time until the budget resets the actual and forecasted cost or usage. Valid values are `DAILY`, `MONTHLY`, `QUARTERLY`, `ANNUALLY`, `CUSTOM`. `CUSTOM` requires both `period.start` and `period.end`. Defaults to `MONTHLY`."
  type        = string
  default     = "MONTHLY"
  nullable    = false

  validation {
    condition     = contains(["DAILY", "MONTHLY", "QUARTERLY", "ANNUALLY", "CUSTOM"], var.time_unit)
    error_message = "Valid values for `time_unit` are `DAILY`, `MONTHLY`, `QUARTERLY`, `ANNUALLY`, `CUSTOM`."
  }
}

variable "period" {
  description = <<EOF
  (Optional) The period of time which is covered by the budget. `period` as defined below.
    (Optional) `start` - The start of the period in UTC, in the format `YYYY-MM-DD_hh:mm`. If not provided, AWS defaults to the start of the current `time_unit`. For example, the first day of the current month for `MONTHLY` budgets.
    (Optional) `end` - The end of the period in UTC, in the format `YYYY-MM-DD_hh:mm`. The end must not come after `2087-06-15_00:00`. If not provided, defaults to `2087-06-15_00:00`. After the end of the period, AWS deletes the budget and its notifications, so the next apply creates the budget again.
  EOF
  type = object({
    start = optional(string)
    end   = optional(string)
  })
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for time in [var.period.start, var.period.end] :
      can(regex("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])_([01]\\d|2[0-3]):[0-5]\\d$", time))
      if time != null
    ])
    error_message = "Valid value for `period.start` and `period.end` is a timestamp in the format `YYYY-MM-DD_hh:mm`."
  }
  validation {
    condition = (var.period.start != null && var.period.end != null
      ? try(timecmp("${replace(var.period.start, "_", "T")}:00Z", "${replace(var.period.end, "_", "T")}:00Z") < 0, false)
      : true
    )
    error_message = "`period.start` must come before `period.end`."
  }
  validation {
    condition = (var.period.end != null
      ? try(timecmp("${replace(var.period.end, "_", "T")}:00Z", "2087-06-15T00:00:00Z") <= 0, false)
      : true
    )
    error_message = "`period.end` must not come after `2087-06-15_00:00`."
  }
  validation {
    condition     = var.time_unit != "CUSTOM" || (var.period.start != null && var.period.end != null)
    error_message = "`period.start` and `period.end` are required if `time_unit` is `CUSTOM`."
  }
}

variable "limit" {
  description = <<EOF
  (Optional) The fixed limit of the budget. Only supported if `type` is `COST` or `USAGE`. Exactly one of `limit`, `planned_limits` and `auto_adjust` is required for `COST` and `USAGE` budgets. `limit` as defined below.
    (Required) `amount` - The amount of the cost or usage which the budget tracks.
    (Optional) `unit` - The unit of measurement of `amount`. Defaults to `USD` for `COST` budgets. Required for `USAGE` budgets, for example `GB` or `Hrs`.
  EOF
  type = object({
    amount = number
    unit   = optional(string)
  })
  default  = null
  nullable = true

  validation {
    condition     = var.limit == null ? true : (var.limit.amount != null && var.limit.amount >= 0)
    error_message = "Valid value for `limit.amount` is a number greater than or equal to `0`."
  }
  validation {
    condition     = var.limit == null ? true : contains(["COST", "USAGE"], var.type)
    error_message = "`limit` is only supported if `type` is `COST` or `USAGE`. The limit of the RI and Savings Plans budgets is always `100` percent."
  }
  validation {
    condition     = var.limit == null ? true : (var.type != "USAGE" || var.limit.unit != null)
    error_message = "`limit.unit` is required if `type` is `USAGE`."
  }
  validation {
    condition = (contains(["COST", "USAGE"], var.type)
      ? length([
        for enabled in [var.limit != null, length(var.planned_limits) > 0, var.auto_adjust != null] :
        enabled
        if enabled
      ]) == 1
      : true
    )
    error_message = "Exactly one of `limit`, `planned_limits` and `auto_adjust` is required if `type` is `COST` or `USAGE`."
  }
}

variable "planned_limits" {
  description = <<EOF
  (Optional) A list of the planned limits of the budget for the upcoming periods. Only supported if `type` is `COST` or `USAGE`, and `time_unit` is `MONTHLY` or `QUARTERLY`. Provide the limits of up to 12 months from the current month for `MONTHLY` budgets, or up to 4 quarters from the current quarter for `QUARTERLY` budgets. After the last planned limit, the budget keeps using it as a fixed limit. Each item of `planned_limits` as defined below.
    (Required) `start` - The start of the period which the limit applies to in UTC, in the format `YYYY-MM-DD_hh:mm`.
    (Required) `amount` - The amount of the cost or usage which the budget tracks for the period.
    (Optional) `unit` - The unit of measurement of `amount`. Defaults to `USD` for `COST` budgets. Required for `USAGE` budgets, for example `GB` or `Hrs`.
  EOF
  type = list(object({
    start  = string
    amount = number
    unit   = optional(string)
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.planned_limits) == 0 || contains(["COST", "USAGE"], var.type)
    error_message = "`planned_limits` is only supported if `type` is `COST` or `USAGE`."
  }
  validation {
    condition     = length(var.planned_limits) == 0 || contains(["MONTHLY", "QUARTERLY"], var.time_unit)
    error_message = "`planned_limits` is only supported if `time_unit` is `MONTHLY` or `QUARTERLY`."
  }
  validation {
    condition     = length(var.planned_limits) <= (var.time_unit == "QUARTERLY" ? 4 : 12)
    error_message = "Up to 12 planned limits are allowed for `MONTHLY` budgets, and up to 4 for `QUARTERLY` budgets."
  }
  validation {
    condition = alltrue([
      for limit in var.planned_limits :
      can(regex("^\\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\\d|3[01])_([01]\\d|2[0-3]):[0-5]\\d$", limit.start))
    ])
    error_message = "Valid value for `start` of `planned_limits` is a timestamp in the format `YYYY-MM-DD_hh:mm`."
  }
  validation {
    condition     = length(distinct(var.planned_limits[*].start)) == length(var.planned_limits)
    error_message = "Each `start` of `planned_limits` must be unique."
  }
  validation {
    condition = alltrue([
      for limit in var.planned_limits :
      limit.amount != null && limit.amount >= 0
    ])
    error_message = "Valid value for `amount` of `planned_limits` is a number greater than or equal to `0`."
  }
  validation {
    condition = var.type != "USAGE" || alltrue([
      for limit in var.planned_limits :
      limit.unit != null
    ])
    error_message = "`unit` of `planned_limits` is required if `type` is `USAGE`."
  }
}

variable "auto_adjust" {
  description = <<EOF
  (Optional) A configuration to adjust the limit of the budget automatically. Only supported if `type` is `COST` or `USAGE`. `auto_adjust` as defined below.
    (Required) `type` - The basis of the limit adjustment. Valid values are `HISTORICAL`, `FORECAST`.
      `HISTORICAL` - Adjusts the limit to the average cost or usage of the past periods.
      `FORECAST` - Adjusts the limit to the forecasted cost or usage.
    (Optional) `lookback_periods` - The number of the past periods which are averaged to adjust the limit. Required if `auto_adjust.type` is `HISTORICAL`. The maximum value is `60` for `DAILY`, `12` for `MONTHLY`, `4` for `QUARTERLY` and `1` for `ANNUALLY` budgets. Only used if `auto_adjust.type` is `HISTORICAL`.
  EOF
  type = object({
    type             = string
    lookback_periods = optional(number)
  })
  default  = null
  nullable = true

  validation {
    condition     = var.auto_adjust == null ? true : contains(["COST", "USAGE"], var.type)
    error_message = "`auto_adjust` is only supported if `type` is `COST` or `USAGE`."
  }
  validation {
    condition     = var.auto_adjust == null ? true : (var.auto_adjust.type != null && contains(["HISTORICAL", "FORECAST"], var.auto_adjust.type))
    error_message = "Valid values for `auto_adjust.type` are `HISTORICAL`, `FORECAST`."
  }
  validation {
    condition = (var.auto_adjust == null
      ? true
      : (var.auto_adjust.type != "HISTORICAL"
        ? true
        : try(alltrue([
          var.auto_adjust.lookback_periods >= 1,
          var.auto_adjust.lookback_periods <= lookup({ "DAILY" = 60, "MONTHLY" = 12, "QUARTERLY" = 4, "ANNUALLY" = 1 }, var.time_unit, 60),
          floor(var.auto_adjust.lookback_periods) == var.auto_adjust.lookback_periods,
        ]), false)
      )
    )
    error_message = "`auto_adjust.lookback_periods` is required if `auto_adjust.type` is `HISTORICAL`. Valid value is an integer from `1` to `60` for `DAILY`, `12` for `MONTHLY`, `4` for `QUARTERLY` and `1` for `ANNUALLY` budgets."
  }
}

variable "metric" {
  description = "(Optional) The metric to aggregate the cost or usage of the budget with. Only supported if `type` is `COST` or `USAGE`, and requires at least one condition in `filter`. Valid values are `UNBLENDED_COST`, `BLENDED_COST`, `AMORTIZED_COST`, `NET_UNBLENDED_COST`, `NET_AMORTIZED_COST` for `COST` budgets, and `USAGE_QUANTITY`, `NORMALIZED_USAGE_AMOUNT`, `HOURS` for `USAGE` budgets. Defaults to `UNBLENDED_COST` for `COST` budgets and `USAGE_QUANTITY` for `USAGE` budgets with a filter."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition = (var.metric == null
      ? true
      : contains(
        (var.type == "COST"
          ? ["UNBLENDED_COST", "BLENDED_COST", "AMORTIZED_COST", "NET_UNBLENDED_COST", "NET_AMORTIZED_COST"]
          : (var.type == "USAGE"
            ? ["USAGE_QUANTITY", "NORMALIZED_USAGE_AMOUNT", "HOURS"]
            : []
          )
        ),
        var.metric,
      )
    )
    error_message = "Valid values for `metric` are `UNBLENDED_COST`, `BLENDED_COST`, `AMORTIZED_COST`, `NET_UNBLENDED_COST`, `NET_AMORTIZED_COST` for `COST` budgets, and `USAGE_QUANTITY`, `NORMALIZED_USAGE_AMOUNT`, `HOURS` for `USAGE` budgets. `metric` is not supported for the RI and Savings Plans budgets."
  }
  validation {
    condition = (var.metric == null
      ? true
      : length(var.filter.dimensions) + length(var.filter.tags) + length(var.filter.cost_categories) > 0
    )
    error_message = "`metric` requires at least one condition in `filter`, because AWS Budgets accepts a metric only together with a filter expression."
  }
}

variable "filter" {
  description = <<EOF
  (Optional) A configuration to filter the cost or usage which the budget tracks. All conditions of `dimensions`, `tags` and `cost_categories` are combined with `AND`, and the values of each condition are combined with `OR`. Adding the first condition to or removing the last condition from `filter` of `COST` and `USAGE` budgets replaces the budget and its actions. For `RI_UTILIZATION` and `RI_COVERAGE` budgets, `filter` requires exactly one `SERVICE` dimension with exactly one value, because AWS Budgets tracks the utilization or coverage of the Reserved Instances of one service at a time. For example, `Amazon Elastic Compute Cloud - Compute`, `Amazon Relational Database Service`, `Amazon Redshift`, `Amazon ElastiCache` or `Amazon OpenSearch Service`. AWS Budgets supports more filters for the RI and Savings Plans budgets, but this module supports only the `SERVICE` dimension for `RI_UTILIZATION` and `RI_COVERAGE` budgets, and no filter for `SAVINGS_PLANS_UTILIZATION` and `SAVINGS_PLANS_COVERAGE` budgets yet. `filter` as defined below.
    (Optional) `dimensions` - A list of conditions to filter by dimension. The `LINKED_ACCOUNT` dimension is not supported in a member account of an organization. Each item of `dimensions` as defined below.
      (Required) `key` - The dimension to filter by. Valid values are `AZ`, `INSTANCE_TYPE`, `LINKED_ACCOUNT`, `LINKED_ACCOUNT_NAME`, `OPERATION`, `PURCHASE_TYPE`, `REGION`, `SERVICE`, `SERVICE_CODE`, `USAGE_TYPE`, `USAGE_TYPE_GROUP`, `RECORD_TYPE`, `OPERATING_SYSTEM`, `TENANCY`, `SCOPE`, `PLATFORM`, `SUBSCRIPTION_ID`, `LEGAL_ENTITY_NAME`, `INVOICING_ENTITY`, `DEPLOYMENT_OPTION`, `DATABASE_ENGINE`, `CACHE_ENGINE`, `INSTANCE_TYPE_FAMILY`, `BILLING_ENTITY`, `RESERVATION_ID`, `RESOURCE_ID`, `RIGHTSIZING_TYPE`, `SAVINGS_PLANS_TYPE`, `SAVINGS_PLAN_ARN`, `PAYMENT_OPTION`, `RESERVATION_MODIFIED`, `TAG_KEY`, `COST_CATEGORY_NAME`.
      (Required) `values` - A set of values of the dimension to match. Each value can have up to 1024 characters.
      (Optional) `match_options` - A set of options to match the values. Up to one option is allowed for a dimension. Valid values are `EQUALS`, `STARTS_WITH`, `ENDS_WITH`, `CONTAINS`, `GREATER_THAN_OR_EQUAL`, `CASE_SENSITIVE`, `CASE_INSENSITIVE`. Defaults to `[]`.
      (Optional) `negated` - Whether to negate the condition, so that the budget tracks the cost or usage which does not match the condition. Defaults to `false`.
    (Optional) `tags` - A list of conditions to filter by cost allocation tag. The tag key must be activated as a cost allocation tag. Each item of `tags` as defined below.
      (Required) `key` - The key of the tag.
      (Required) `values` - A set of values of the tag to match. Each value can have up to 1024 characters.
      (Optional) `match_options` - A set of options to match the values. Valid values are `EQUALS`, `STARTS_WITH`, `ENDS_WITH`, `CONTAINS`, `GREATER_THAN_OR_EQUAL`, `CASE_SENSITIVE`, `CASE_INSENSITIVE`. Defaults to `[]`.
      (Optional) `negated` - Whether to negate the condition, so that the budget tracks the cost or usage which does not match the condition. Defaults to `false`.
    (Optional) `cost_categories` - A list of conditions to filter by cost category. Each item of `cost_categories` as defined below.
      (Required) `key` - The name of the cost category.
      (Required) `values` - A set of values of the cost category to match. Each value can have up to 1024 characters.
      (Optional) `match_options` - A set of options to match the values. Valid values are `EQUALS`, `STARTS_WITH`, `ENDS_WITH`, `CONTAINS`, `GREATER_THAN_OR_EQUAL`, `CASE_SENSITIVE`, `CASE_INSENSITIVE`. Defaults to `[]`.
      (Optional) `negated` - Whether to negate the condition, so that the budget tracks the cost or usage which does not match the condition. Defaults to `false`.
  EOF
  type = object({
    dimensions = optional(list(object({
      key           = string
      values        = set(string)
      match_options = optional(set(string), [])
      negated       = optional(bool, false)
    })), [])
    tags = optional(list(object({
      key           = string
      values        = set(string)
      match_options = optional(set(string), [])
      negated       = optional(bool, false)
    })), [])
    cost_categories = optional(list(object({
      key           = string
      values        = set(string)
      match_options = optional(set(string), [])
      negated       = optional(bool, false)
    })), [])
  })
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for dimension in var.filter.dimensions :
      dimension.key != null && contains(["AZ", "INSTANCE_TYPE", "LINKED_ACCOUNT", "LINKED_ACCOUNT_NAME", "OPERATION", "PURCHASE_TYPE", "REGION", "SERVICE", "SERVICE_CODE", "USAGE_TYPE", "USAGE_TYPE_GROUP", "RECORD_TYPE", "OPERATING_SYSTEM", "TENANCY", "SCOPE", "PLATFORM", "SUBSCRIPTION_ID", "LEGAL_ENTITY_NAME", "INVOICING_ENTITY", "DEPLOYMENT_OPTION", "DATABASE_ENGINE", "CACHE_ENGINE", "INSTANCE_TYPE_FAMILY", "BILLING_ENTITY", "RESERVATION_ID", "RESOURCE_ID", "RIGHTSIZING_TYPE", "SAVINGS_PLANS_TYPE", "SAVINGS_PLAN_ARN", "PAYMENT_OPTION", "RESERVATION_MODIFIED", "TAG_KEY", "COST_CATEGORY_NAME"], dimension.key)
    ])
    error_message = "Valid values for `key` of `filter.dimensions` are `AZ`, `INSTANCE_TYPE`, `LINKED_ACCOUNT`, `LINKED_ACCOUNT_NAME`, `OPERATION`, `PURCHASE_TYPE`, `REGION`, `SERVICE`, `SERVICE_CODE`, `USAGE_TYPE`, `USAGE_TYPE_GROUP`, `RECORD_TYPE`, `OPERATING_SYSTEM`, `TENANCY`, `SCOPE`, `PLATFORM`, `SUBSCRIPTION_ID`, `LEGAL_ENTITY_NAME`, `INVOICING_ENTITY`, `DEPLOYMENT_OPTION`, `DATABASE_ENGINE`, `CACHE_ENGINE`, `INSTANCE_TYPE_FAMILY`, `BILLING_ENTITY`, `RESERVATION_ID`, `RESOURCE_ID`, `RIGHTSIZING_TYPE`, `SAVINGS_PLANS_TYPE`, `SAVINGS_PLAN_ARN`, `PAYMENT_OPTION`, `RESERVATION_MODIFIED`, `TAG_KEY`, `COST_CATEGORY_NAME`."
  }
  validation {
    condition = alltrue(flatten([
      for condition in concat(var.filter.dimensions, var.filter.tags, var.filter.cost_categories) : [
        for option in condition.match_options :
        contains(["EQUALS", "STARTS_WITH", "ENDS_WITH", "CONTAINS", "GREATER_THAN_OR_EQUAL", "CASE_SENSITIVE", "CASE_INSENSITIVE"], option)
      ]
    ]))
    error_message = "Valid values for `match_options` of `filter` are `EQUALS`, `STARTS_WITH`, `ENDS_WITH`, `CONTAINS`, `GREATER_THAN_OR_EQUAL`, `CASE_SENSITIVE`, `CASE_INSENSITIVE`. `ABSENT` is not supported."
  }
  validation {
    condition = alltrue([
      for dimension in var.filter.dimensions :
      length(dimension.match_options) <= 1
    ])
    error_message = "Up to one option is allowed for `match_options` of `filter.dimensions`."
  }
  validation {
    condition = alltrue([
      for condition in concat(var.filter.dimensions, var.filter.tags, var.filter.cost_categories) :
      condition.values != null && length(condition.values) > 0 && alltrue([
        for value in condition.values :
        value != null && length(value) <= 1024
      ])
    ])
    error_message = "Each condition of `filter` requires at least one value in `values`, and each value can have up to 1024 characters."
  }
  validation {
    condition = alltrue([
      for condition in concat(var.filter.tags, var.filter.cost_categories) :
      condition.key != null && length(condition.key) > 0 && length(condition.key) <= 1024
    ])
    error_message = "Valid value for `key` of `filter.tags` and `filter.cost_categories` is a string of 1 to 1024 characters."
  }
  validation {
    condition = (contains(["RI_UTILIZATION", "RI_COVERAGE"], var.type)
      ? alltrue([
        length(var.filter.dimensions) == 1,
        length(var.filter.tags) == 0,
        length(var.filter.cost_categories) == 0,
        alltrue([
          for dimension in var.filter.dimensions :
          dimension.key == "SERVICE" && dimension.values != null && length(dimension.values) == 1 && length(dimension.match_options) == 0 && !dimension.negated
        ]),
      ])
      : true
    )
    error_message = "`filter` of `RI_UTILIZATION` and `RI_COVERAGE` budgets requires exactly one `SERVICE` dimension with exactly one value, without `match_options` and `negated`. This module does not support the other filters for these budgets yet."
  }
  validation {
    condition = (contains(["SAVINGS_PLANS_UTILIZATION", "SAVINGS_PLANS_COVERAGE"], var.type)
      ? length(var.filter.dimensions) + length(var.filter.tags) + length(var.filter.cost_categories) == 0
      : true
    )
    error_message = "This module does not support `filter` for `SAVINGS_PLANS_UTILIZATION` and `SAVINGS_PLANS_COVERAGE` budgets yet."
  }
}

variable "billing_view" {
  description = "(Optional) The ARN of the billing view which the budget tracks the cost or usage of. A custom billing view limits the budget to a subset of the cost and usage, including a billing view which is shared from another account via AWS RAM (Resource Access Manager). If not provided, the budget tracks the primary billing view of the account."
  type        = string
  default     = null
  nullable    = true

  validation {
    condition = (var.billing_view == null
      ? true
      : can(regex("^arn:aws[a-z-]*:billing::[0-9]{12}:billingview/[a-zA-Z0-9/:_+=.@-]{0,75}[a-zA-Z0-9]$", var.billing_view))
    )
    error_message = "Valid value for `billing_view` is an ARN of the billing view."
  }
}

variable "notifications" {
  description = <<EOF
  (Optional) A list of notifications of the budget. AWS Budgets notifies the subscribers when the actual or forecasted cost or usage crosses the threshold. Each notification requires at least one subscriber with `emails` or `sns_topic`. Up to 10 notifications are allowed. Each item of `notifications` as defined below.
    (Optional) `type` - The type of the value to notify on. Valid values are `ACTUAL`, `FORECASTED`. Defaults to `ACTUAL`.
    (Optional) `comparison` - The comparison operator between the value and the threshold. Valid values are `GREATER_THAN`, `LESS_THAN`, `EQUAL_TO`. Defaults to `GREATER_THAN` for `COST` and `USAGE` budgets, and `LESS_THAN` for the RI and Savings Plans budgets.
    (Required) `threshold` - The threshold of the notification.
    (Optional) `threshold_type` - The type of `threshold`. Valid values are `PERCENTAGE`, `ABSOLUTE_VALUE`. Defaults to `PERCENTAGE`.
    (Optional) `emails` - A set of email addresses to notify. Up to 10 email addresses are allowed. Defaults to `[]`.
    (Optional) `sns_topic` - The ARN of the SNS topic to notify. The SNS topic must be in the same account, and its policy must allow `budgets.amazonaws.com` to publish messages.
  EOF
  type = list(object({
    type           = optional(string, "ACTUAL")
    comparison     = optional(string)
    threshold      = number
    threshold_type = optional(string, "PERCENTAGE")
    emails         = optional(set(string), [])
    sns_topic      = optional(string)
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.notifications) <= 10
    error_message = "Up to 10 notifications are allowed."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      contains(["ACTUAL", "FORECASTED"], notification.type)
    ])
    error_message = "Valid values for `type` of `notifications` are `ACTUAL`, `FORECASTED`."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      contains(["GREATER_THAN", "LESS_THAN", "EQUAL_TO"], notification.comparison)
      if notification.comparison != null
    ])
    error_message = "Valid values for `comparison` of `notifications` are `GREATER_THAN`, `LESS_THAN`, `EQUAL_TO`."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      contains(["PERCENTAGE", "ABSOLUTE_VALUE"], notification.threshold_type)
    ])
    error_message = "Valid values for `threshold_type` of `notifications` are `PERCENTAGE`, `ABSOLUTE_VALUE`."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      notification.threshold != null && notification.threshold >= 0 && notification.threshold <= 15000000000000
    ])
    error_message = "Valid value for `threshold` of `notifications` is a number from `0` to `15000000000000`."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      length(notification.emails) > 0 || notification.sns_topic != null
    ])
    error_message = "Each notification requires at least one subscriber with `emails` or `sns_topic`."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      length(notification.emails) <= 10
    ])
    error_message = "Up to 10 email addresses are allowed for `emails` of each notification."
  }
  validation {
    condition = alltrue(flatten([
      for notification in var.notifications : [
        for email in notification.emails :
        can(regex("^[^@\\s]+@[^@\\s]+$", email))
      ]
    ]))
    error_message = "Valid value for each of `emails` of `notifications` is an email address."
  }
  validation {
    condition = alltrue([
      for notification in var.notifications :
      can(regex("^arn:aws[a-z-]*:sns:[a-z0-9-]+:\\d{12}:[a-zA-Z0-9_-]+(\\.fifo)?$", notification.sns_topic))
      if notification.sns_topic != null
    ])
    error_message = "Valid value for `sns_topic` of `notifications` is an ARN of the SNS topic."
  }
  validation {
    condition = length(distinct([
      for notification in var.notifications :
      jsonencode([
        notification.type,
        (notification.comparison != null
          ? notification.comparison
          : (contains(["COST", "USAGE"], var.type) ? "GREATER_THAN" : "LESS_THAN")
        ),
        notification.threshold,
        notification.threshold_type,
      ])
    ])) == length(var.notifications)
    error_message = "Each notification must be unique by `type`, `comparison`, `threshold` and `threshold_type`."
  }
}

variable "actions" {
  description = <<EOF
  (Optional) A list of budget actions which run when the actual or forecasted cost or usage crosses the threshold. Only supported if `type` is `COST` or `USAGE`. AWS Budgets assumes the default execution role, or `execution_role`, to run and to reverse the actions. Up to 10 actions are allowed. The first two budgets with actions of an account are free each month, and each additional one costs $0.10 per day. Each item of `actions` as defined below.
    (Required) `name` - The name of the budget action. This value is only used internally within Terraform code.
    (Required) `type` - The type of the budget action. Valid values are `APPLY_IAM_POLICY`, `APPLY_SCP_POLICY`, `RUN_SSM_DOCUMENTS`.
      `APPLY_IAM_POLICY` - Attaches the IAM policy of `iam` to the IAM roles, groups or users.
      `APPLY_SCP_POLICY` - Attaches the service control policy of `scp` to the organization root, organizational units or accounts. Only the management account of the organization can apply SCPs.
      `RUN_SSM_DOCUMENTS` - Stops the EC2 or RDS instances of `ssm` in the same account with AWS Systems Manager automation.
    (Optional) `approval` - Whether to run the action automatically or after a manual approval. Valid values are `AUTOMATIC`, `MANUAL`. Defaults to `MANUAL`.
    (Optional) `notification_type` - The type of the value to run the action on. Valid values are `ACTUAL`, `FORECASTED`. Defaults to `ACTUAL`.
    (Required) `threshold` - The threshold to run the action. Valid value is a number from `0` to `40000000000`.
    (Optional) `threshold_type` - The type of `threshold`. Valid values are `PERCENTAGE`, `ABSOLUTE_VALUE`. Defaults to `PERCENTAGE`.
    (Optional) `iam` - The configuration of the IAM policy to attach. Required if `type` is `APPLY_IAM_POLICY`. `iam` as defined below.
      (Required) `policy` - The ARN of the IAM policy to attach.
      (Optional) `roles` - A set of names of the IAM roles to attach the policy to, without a path. Up to 100 roles are allowed. Defaults to `[]`.
      (Optional) `groups` - A set of names of the IAM groups to attach the policy to, without a path. Up to 100 groups are allowed. Defaults to `[]`.
      (Optional) `users` - A set of names of the IAM users to attach the policy to, without a path. Up to 100 users are allowed. Defaults to `[]`.
    (Optional) `scp` - The configuration of the service control policy to attach. Required if `type` is `APPLY_SCP_POLICY`. `scp` as defined below.
      (Required) `policy` - The ID of the service control policy to attach. For example, `p-examplepolicyid111`.
      (Required) `targets` - A set of IDs of the organization root, organizational units or accounts to attach the policy to. Up to 100 targets are allowed.
    (Optional) `ssm` - The configuration of the instances to stop. Required if `type` is `RUN_SSM_DOCUMENTS`. `ssm` as defined below.
      (Required) `action` - The action to run on the instances. Valid values are `STOP_EC2_INSTANCES`, `STOP_RDS_INSTANCES`.
      (Required) `region` - The region of the instances.
      (Required) `instances` - A set of IDs of the EC2 instances, or identifiers of the RDS DB instances to stop. Up to 100 instances are allowed.
    (Optional) `emails` - A set of email addresses to notify of the action. Up to 10 email addresses are allowed. Defaults to `[]`.
    (Optional) `sns_topic` - The ARN of the SNS topic to notify of the action.
    (Optional) `tags` - A map of tags to add to the budget action. Defaults to `{}`.
  EOF
  type = list(object({
    name              = string
    type              = string
    approval          = optional(string, "MANUAL")
    notification_type = optional(string, "ACTUAL")
    threshold         = number
    threshold_type    = optional(string, "PERCENTAGE")

    iam = optional(object({
      policy = string
      roles  = optional(set(string), [])
      groups = optional(set(string), [])
      users  = optional(set(string), [])
    }))
    scp = optional(object({
      policy  = string
      targets = set(string)
    }))
    ssm = optional(object({
      action    = string
      region    = string
      instances = set(string)
    }))

    emails    = optional(set(string), [])
    sns_topic = optional(string)

    tags = optional(map(string), {})
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(var.actions) == 0 || contains(["COST", "USAGE"], var.type)
    error_message = "`actions` is only supported if `type` is `COST` or `USAGE`."
  }
  validation {
    condition     = length(var.actions) <= 10
    error_message = "Up to 10 actions are allowed."
  }
  validation {
    condition     = length(distinct(var.actions[*].name)) == length(var.actions)
    error_message = "Each `name` of `actions` must be unique."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      action.type != null && contains(["APPLY_IAM_POLICY", "APPLY_SCP_POLICY", "RUN_SSM_DOCUMENTS"], action.type)
    ])
    error_message = "Valid values for `type` of `actions` are `APPLY_IAM_POLICY`, `APPLY_SCP_POLICY`, `RUN_SSM_DOCUMENTS`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      contains(["AUTOMATIC", "MANUAL"], action.approval)
    ])
    error_message = "Valid values for `approval` of `actions` are `AUTOMATIC`, `MANUAL`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      contains(["ACTUAL", "FORECASTED"], action.notification_type)
    ])
    error_message = "Valid values for `notification_type` of `actions` are `ACTUAL`, `FORECASTED`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      contains(["PERCENTAGE", "ABSOLUTE_VALUE"], action.threshold_type)
    ])
    error_message = "Valid values for `threshold_type` of `actions` are `PERCENTAGE`, `ABSOLUTE_VALUE`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      action.threshold != null && action.threshold >= 0 && action.threshold <= 40000000000
    ])
    error_message = "Valid value for `threshold` of `actions` is a number from `0` to `40000000000`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      anytrue([
        action.type == "APPLY_IAM_POLICY" && action.iam != null,
        action.type == "APPLY_SCP_POLICY" && action.scp != null,
        action.type == "RUN_SSM_DOCUMENTS" && action.ssm != null,
      ])
    ])
    error_message = "`iam` is required for `APPLY_IAM_POLICY` actions, `scp` for `APPLY_SCP_POLICY` actions and `ssm` for `RUN_SSM_DOCUMENTS` actions."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      alltrue([
        can(regex("^arn:aws[a-z-]*:iam::(aws|\\d{12}):policy/[\\w+=,.@/-]+$", action.iam.policy)),
        length(action.iam.roles) + length(action.iam.groups) + length(action.iam.users) > 0,
        length(action.iam.roles) <= 100,
        length(action.iam.groups) <= 100,
        length(action.iam.users) <= 100,
        alltrue([
          for name in setunion(action.iam.roles, action.iam.groups, action.iam.users) :
          can(regex("^[\\w+=,.@-]{1,128}$", name))
        ]),
      ])
      if action.type == "APPLY_IAM_POLICY" && action.iam != null
    ])
    error_message = "`iam.policy` of `APPLY_IAM_POLICY` actions must be an ARN of the IAM policy, and at least one of `iam.roles`, `iam.groups` and `iam.users` is required. Up to 100 names without a path are allowed for each of them."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      try(alltrue([
        can(regex("^p-[0-9a-zA-Z_]{8,128}$", action.scp.policy)),
        length(action.scp.targets) > 0,
        length(action.scp.targets) <= 100,
        alltrue([
          for target in action.scp.targets :
          can(regex("^(r-[0-9a-z]{4,32}|\\d{12}|ou-[0-9a-z]{4,32}-[a-z0-9]{8,32})$", target))
        ]),
      ]), false)
      if action.type == "APPLY_SCP_POLICY" && action.scp != null
    ])
    error_message = "`scp.policy` of `APPLY_SCP_POLICY` actions must be an ID of the service control policy (`p-*`), and `scp.targets` requires 1 to 100 IDs of the organization root (`r-*`), organizational units (`ou-*`) or accounts."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      try(alltrue([
        contains(["STOP_EC2_INSTANCES", "STOP_RDS_INSTANCES"], action.ssm.action),
        can(regex("^[a-z]{2}(-[a-z]+)+-\\d+$", action.ssm.region)),
        length(action.ssm.instances) > 0,
        length(action.ssm.instances) <= 100,
        alltrue([
          for instance in action.ssm.instances :
          can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]*$", instance))
        ]),
      ]), false)
      if action.type == "RUN_SSM_DOCUMENTS" && action.ssm != null
    ])
    error_message = "Valid values for `ssm.action` of `RUN_SSM_DOCUMENTS` actions are `STOP_EC2_INSTANCES`, `STOP_RDS_INSTANCES`. `ssm.region` must be a region code, and `ssm.instances` requires 1 to 100 IDs of the EC2 instances or identifiers of the RDS DB instances."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      length(action.emails) > 0 || action.sns_topic != null
    ])
    error_message = "Each action requires at least one subscriber with `emails` or `sns_topic`."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      length(action.emails) <= 10
    ])
    error_message = "Up to 10 email addresses are allowed for `emails` of each action."
  }
  validation {
    condition = alltrue(flatten([
      for action in var.actions : [
        for email in action.emails :
        can(regex("^[^@\\s]+@[^@\\s]+$", email))
      ]
    ]))
    error_message = "Valid value for each of `emails` of `actions` is an email address."
  }
  validation {
    condition = alltrue([
      for action in var.actions :
      can(regex("^arn:aws[a-z-]*:sns:[a-z0-9-]+:\\d{12}:[a-zA-Z0-9_-]+(\\.fifo)?$", action.sns_topic))
      if action.sns_topic != null
    ])
    error_message = "Valid value for `sns_topic` of `actions` is an ARN of the SNS topic."
  }
}

variable "default_execution_role" {
  description = <<EOF
  (Optional) A configuration for the default execution role which AWS Budgets assumes to run and to reverse the budget actions. The default execution role is created only if `actions` is not empty. Its trust policy only allows AWS Budgets of the current account, and its inline policy only allows the IAM policies, service control policies, principals, targets and instances of `actions`. Use `execution_role` if `default_execution_role.enabled` is `false`. `default_execution_role` as defined below.
    (Optional) `enabled` - Whether to create the default execution role. Defaults to `true`.
    (Optional) `name` - The name of the default execution role. Defaults to `budget-$${var.name}-execution`.
    (Optional) `path` - The path of the default execution role. Defaults to `/`.
    (Optional) `description` - The description of the default execution role.
    (Optional) `policies` - A list of IAM policy ARNs to attach to the default execution role. Defaults to `[]`.
    (Optional) `inline_policies` - A Map of inline IAM policies to attach to the default execution role. (`name` => `policy`).
    (Optional) `permissions_boundary` - The ARN of the IAM policy to use as permissions boundary for the default execution role.
  EOF
  type = object({
    enabled     = optional(bool, true)
    name        = optional(string)
    path        = optional(string, "/")
    description = optional(string, "Managed by Terraform.")

    policies             = optional(list(string), [])
    inline_policies      = optional(map(string), {})
    permissions_boundary = optional(string)
  })
  default  = {}
  nullable = false
}

variable "execution_role" {
  description = <<EOF
  (Optional) The ARN (Amazon Resource Name) of the IAM role which AWS Budgets assumes to run and to reverse the budget actions. Only required if `default_execution_role.enabled` is `false` and `actions` is not empty. Ignored if `default_execution_role.enabled` is `true`.
  EOF
  type        = string
  default     = null
  nullable    = true

  validation {
    condition = (var.execution_role == null
      ? true
      : can(regex("^arn:aws[a-z-]*:iam::\\d{12}:role/.+$", var.execution_role))
    )
    error_message = "Valid value for `execution_role` is an ARN of the IAM role."
  }
  validation {
    condition     = var.default_execution_role.enabled || length(var.actions) == 0 || var.execution_role != null
    error_message = "`execution_role` is required if `default_execution_role.enabled` is `false` and `actions` is not empty."
  }
}

variable "service_catalog_associations" {
  description = <<EOF
  (Optional) A list of AWS Service Catalog portfolios or products to associate the budget with. The budget shows up on the portfolio or product in the AWS Service Catalog console. Each portfolio or product can have only one budget. Each item of `service_catalog_associations` as defined below.
    (Required) `name` - The name of the association. This value is only used internally within Terraform code.
    (Optional) `region` - The region of the portfolio or product. Defaults to the region of the AWS provider.
    (Required) `resource` - The ID of the portfolio (`port-*`) or product (`prod-*`) to associate the budget with.
  EOF
  type = list(object({
    name     = string
    region   = optional(string)
    resource = string
  }))
  default  = []
  nullable = false

  validation {
    condition     = length(distinct(var.service_catalog_associations[*].name)) == length(var.service_catalog_associations)
    error_message = "Each `name` of `service_catalog_associations` must be unique."
  }
  validation {
    condition = length(distinct([
      for association in var.service_catalog_associations :
      jsonencode([association.region, association.resource])
    ])) == length(var.service_catalog_associations)
    error_message = "Each portfolio or product can have only one budget, so each pair of `region` and `resource` of `service_catalog_associations` must be unique."
  }
  validation {
    condition = alltrue([
      for association in var.service_catalog_associations :
      can(regex("^(port|prod)-[a-zA-Z0-9]+$", association.resource))
    ])
    error_message = "Valid value for `resource` of `service_catalog_associations` is an ID of the AWS Service Catalog portfolio (`port-*`) or product (`prod-*`)."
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
