locals {
  metadata = {
    package = "terraform-aws-cost"
    version = trimspace(file("${path.module}/../../VERSION"))
    module  = basename(path.module)
    name    = var.name
  }
  module_tags = var.module_tags_enabled ? {
    "module.terraform.io/package"   = local.metadata.package
    "module.terraform.io/version"   = local.metadata.version
    "module.terraform.io/name"      = local.metadata.module
    "module.terraform.io/full-name" = "${local.metadata.package}/${local.metadata.module}"
    "module.terraform.io/instance"  = local.metadata.name
  } : {}
}

locals {
  types = {
    "COST" = {
      family             = "COST_USAGE"
      filter             = "EXPRESSION"
      default_metric     = "UNBLENDED_COST"
      default_unit       = "USD"
      default_comparison = "GREATER_THAN"
    }
    "USAGE" = {
      family             = "COST_USAGE"
      filter             = "EXPRESSION"
      default_metric     = "USAGE_QUANTITY"
      default_unit       = null
      default_comparison = "GREATER_THAN"
    }
    "RI_UTILIZATION" = {
      family             = "RI_SP"
      filter             = "SERVICE"
      default_metric     = null
      default_unit       = "PERCENTAGE"
      default_comparison = "LESS_THAN"
    }
    "RI_COVERAGE" = {
      family             = "RI_SP"
      filter             = "SERVICE"
      default_metric     = null
      default_unit       = "PERCENTAGE"
      default_comparison = "LESS_THAN"
    }
    "SAVINGS_PLANS_UTILIZATION" = {
      family             = "RI_SP"
      filter             = "NONE"
      default_metric     = null
      default_unit       = "PERCENTAGE"
      default_comparison = "LESS_THAN"
    }
    "SAVINGS_PLANS_COVERAGE" = {
      family             = "RI_SP"
      filter             = "NONE"
      default_metric     = null
      default_unit       = "PERCENTAGE"
      default_comparison = "LESS_THAN"
    }
  }
  type = local.types[var.type]

  metrics = {
    "UNBLENDED_COST"          = "UnblendedCost"
    "BLENDED_COST"            = "BlendedCost"
    "AMORTIZED_COST"          = "AmortizedCost"
    "NET_UNBLENDED_COST"      = "NetUnblendedCost"
    "NET_AMORTIZED_COST"      = "NetAmortizedCost"
    "USAGE_QUANTITY"          = "UsageQuantity"
    "NORMALIZED_USAGE_AMOUNT" = "NormalizedUsageAmount"
    "HOURS"                   = "Hours"
  }
  metric = var.metric != null ? var.metric : local.type.default_metric

  filter_conditions = concat(
    [
      for condition in var.filter.dimensions : {
        kind          = "DIMENSION"
        key           = condition.key
        values        = condition.values
        match_options = condition.match_options
        negated       = condition.negated
      }
    ],
    [
      for condition in var.filter.tags : {
        kind          = "TAG"
        key           = condition.key
        values        = condition.values
        match_options = condition.match_options
        negated       = condition.negated
      }
    ],
    [
      for condition in var.filter.cost_categories : {
        kind          = "COST_CATEGORY"
        key           = condition.key
        values        = condition.values
        match_options = condition.match_options
        negated       = condition.negated
      }
    ],
  )
  filter_expression_enabled = local.type.filter == "EXPRESSION" && length(local.filter_conditions) > 0

  filter_mode = (local.type.filter == "EXPRESSION" && !local.filter_expression_enabled
    ? "NONE"
    : local.type.filter
  )

  filter_root_conditions = (local.filter_expression_enabled && length(local.filter_conditions) == 1
    ? local.filter_conditions
    : []
  )
  filter_and_conditions = (local.filter_expression_enabled && length(local.filter_conditions) > 1
    ? local.filter_conditions
    : []
  )
}


###################################################
# Budget
###################################################

# INFO: The provider sends stale computed values when `type` or the filter mode changes in place.
resource "terraform_data" "replace_trigger" {
  input = {
    type   = var.type
    filter = local.filter_mode
  }
}

# INFO: Not supported attributes
# - `account_id`
# - `cost_types`
# - `name_prefix`
resource "aws_budgets_budget" "this" {
  name        = var.name
  budget_type = var.type

  ## Period
  time_unit         = var.time_unit
  time_period_start = var.period.start
  time_period_end   = var.period.end

  ## Limit
  # INFO: AWS returns the amounts with a decimal place, for example `100.0`.
  limit_amount = (local.type.family == "RI_SP"
    ? "100.0"
    : (var.limit != null
      ? (floor(var.limit.amount) == var.limit.amount ? format("%.1f", var.limit.amount) : tostring(var.limit.amount))
      : null
    )
  )
  limit_unit = (local.type.family == "RI_SP"
    ? local.type.default_unit
    : (var.limit != null
      ? (var.limit.unit != null ? var.limit.unit : local.type.default_unit)
      : null
    )
  )

  dynamic "planned_limit" {
    for_each = local.type.family == "COST_USAGE" ? var.planned_limits : []
    iterator = limit

    content {
      start_time = limit.value.start
      amount     = floor(limit.value.amount) == limit.value.amount ? format("%.1f", limit.value.amount) : tostring(limit.value.amount)
      unit       = limit.value.unit != null ? limit.value.unit : local.type.default_unit
    }
  }

  dynamic "auto_adjust_data" {
    for_each = (local.type.family == "COST_USAGE" && var.auto_adjust != null) ? [var.auto_adjust] : []
    iterator = adjust

    content {
      auto_adjust_type = adjust.value.type

      dynamic "historical_options" {
        for_each = adjust.value.type == "HISTORICAL" ? [adjust.value] : []
        iterator = historical

        content {
          budget_adjustment_period = historical.value.lookback_periods
        }
      }
    }
  }

  ## Scope
  billing_view_arn = var.billing_view

  metrics = local.filter_expression_enabled ? [local.metrics[local.metric]] : null

  dynamic "filter_expression" {
    for_each = local.filter_expression_enabled ? ["go"] : []

    content {
      ## Single condition
      dynamic "dimensions" {
        for_each = [
          for condition in local.filter_root_conditions :
          condition
          if condition.kind == "DIMENSION" && !condition.negated
        ]
        iterator = condition

        content {
          key           = condition.value.key
          values        = condition.value.values
          match_options = length(condition.value.match_options) > 0 ? condition.value.match_options : null
        }
      }
      dynamic "tags" {
        for_each = [
          for condition in local.filter_root_conditions :
          condition
          if condition.kind == "TAG" && !condition.negated
        ]
        iterator = condition

        content {
          key           = condition.value.key
          values        = condition.value.values
          match_options = length(condition.value.match_options) > 0 ? condition.value.match_options : null
        }
      }
      dynamic "cost_categories" {
        for_each = [
          for condition in local.filter_root_conditions :
          condition
          if condition.kind == "COST_CATEGORY" && !condition.negated
        ]
        iterator = condition

        content {
          key           = condition.value.key
          values        = condition.value.values
          match_options = length(condition.value.match_options) > 0 ? condition.value.match_options : null
        }
      }

      ## Single negated condition
      dynamic "not" {
        for_each = [
          for condition in local.filter_root_conditions :
          condition
          if condition.negated
        ]
        iterator = condition

        content {
          dynamic "dimensions" {
            for_each = condition.value.kind == "DIMENSION" ? [condition.value] : []

            content {
              key           = dimensions.value.key
              values        = dimensions.value.values
              match_options = length(dimensions.value.match_options) > 0 ? dimensions.value.match_options : null
            }
          }
          dynamic "tags" {
            for_each = condition.value.kind == "TAG" ? [condition.value] : []

            content {
              key           = tags.value.key
              values        = tags.value.values
              match_options = length(tags.value.match_options) > 0 ? tags.value.match_options : null
            }
          }
          dynamic "cost_categories" {
            for_each = condition.value.kind == "COST_CATEGORY" ? [condition.value] : []

            content {
              key           = cost_categories.value.key
              values        = cost_categories.value.values
              match_options = length(cost_categories.value.match_options) > 0 ? cost_categories.value.match_options : null
            }
          }
        }
      }

      ## Multiple conditions combined with `and`
      dynamic "and" {
        for_each = local.filter_and_conditions
        iterator = condition

        content {
          dynamic "dimensions" {
            for_each = (condition.value.kind == "DIMENSION" && !condition.value.negated) ? [condition.value] : []

            content {
              key           = dimensions.value.key
              values        = dimensions.value.values
              match_options = length(dimensions.value.match_options) > 0 ? dimensions.value.match_options : null
            }
          }
          dynamic "tags" {
            for_each = (condition.value.kind == "TAG" && !condition.value.negated) ? [condition.value] : []

            content {
              key           = tags.value.key
              values        = tags.value.values
              match_options = length(tags.value.match_options) > 0 ? tags.value.match_options : null
            }
          }
          dynamic "cost_categories" {
            for_each = (condition.value.kind == "COST_CATEGORY" && !condition.value.negated) ? [condition.value] : []

            content {
              key           = cost_categories.value.key
              values        = cost_categories.value.values
              match_options = length(cost_categories.value.match_options) > 0 ? cost_categories.value.match_options : null
            }
          }
          dynamic "not" {
            for_each = condition.value.negated ? [condition.value] : []
            iterator = negated

            content {
              dynamic "dimensions" {
                for_each = negated.value.kind == "DIMENSION" ? [negated.value] : []

                content {
                  key           = dimensions.value.key
                  values        = dimensions.value.values
                  match_options = length(dimensions.value.match_options) > 0 ? dimensions.value.match_options : null
                }
              }
              dynamic "tags" {
                for_each = negated.value.kind == "TAG" ? [negated.value] : []

                content {
                  key           = tags.value.key
                  values        = tags.value.values
                  match_options = length(tags.value.match_options) > 0 ? tags.value.match_options : null
                }
              }
              dynamic "cost_categories" {
                for_each = negated.value.kind == "COST_CATEGORY" ? [negated.value] : []

                content {
                  key           = cost_categories.value.key
                  values        = cost_categories.value.values
                  match_options = length(cost_categories.value.match_options) > 0 ? cost_categories.value.match_options : null
                }
              }
            }
          }
        }
      }
    }
  }

  dynamic "cost_filter" {
    for_each = local.type.filter == "SERVICE" ? var.filter.dimensions : []
    iterator = filter

    content {
      name   = "Service"
      values = filter.value.values
    }
  }

  ## Notifications
  dynamic "notification" {
    for_each = var.notifications

    content {
      notification_type = notification.value.type
      comparison_operator = (notification.value.comparison != null
        ? notification.value.comparison
        : local.type.default_comparison
      )
      threshold      = notification.value.threshold
      threshold_type = notification.value.threshold_type

      subscriber_email_addresses = notification.value.emails
      subscriber_sns_topic_arns = (notification.value.sns_topic != null
        ? [notification.value.sns_topic]
        : []
      )
    }
  }

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )

  lifecycle {
    replace_triggered_by = [
      terraform_data.replace_trigger,
    ]
  }
}
