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
  # INFO: The capabilities of each budget type.
  # - `family`: `COST_USAGE` budgets support `limit`, `planned_limits`, `auto_adjust`,
  #   `metric` and `actions`. `RI_SP` budgets always have a fixed limit of `100` percent.
  # - `filter`: `EXPRESSION` renders `filter_expression` and `metrics`, `SERVICE` renders
  #   a single `Service` cost filter, and `NONE` renders no filter.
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

  # INFO: The filter which is rendered for the budget, as `filter` of `types`. The cost and
  # usage budgets without any condition in `filter` render no filter.
  filter_mode = (local.type.filter == "EXPRESSION" && !local.filter_expression_enabled
    ? "NONE"
    : local.type.filter
  )

  # INFO: A filter expression has exactly one root. A single condition is the root itself,
  # and multiple conditions are combined with `and` (at least 2 operands). A negated
  # condition is wrapped with `not`. The deepest expression is `and` > `not` > condition,
  # which is within the nesting depth limit of AWS Budgets.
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

# INFO: The provider updates `budget_type` in place, but `cost_filter`, `cost_types`,
# `limit_amount`, `limit_unit` and `time_period_start` are optional and computed, so their
# values in the state are sent again when they are omitted from the configuration. The
# budget and its actions are replaced when `type` or the rendered filter (`filter_mode`)
# changes, so that the values of the previous type or filter are never sent again.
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
# INFO: `cost_filter` is only used internally for the `Service` filter of `RI_UTILIZATION`
# and `RI_COVERAGE` budgets, as the acceptance tests of the provider do.
resource "aws_budgets_budget" "this" {
  name        = var.name
  budget_type = var.type


  ## Period
  time_unit         = var.time_unit
  time_period_start = var.period.start
  time_period_end   = var.period.end


  ## Limit
  # INFO: AWS Budgets returns the amounts with at least one decimal place, for example `100.0`
  # for `100`. The elements of the `planned_limit` set are compared with their raw amounts, so
  # the amounts are rendered in the same way to avoid a perpetual diff.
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
