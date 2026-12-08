output "id" {
  description = "The ID of the budget."
  value       = aws_budgets_budget.this.id
}

output "arn" {
  description = "The ARN of the budget."
  value       = aws_budgets_budget.this.arn
}

output "name" {
  description = "The name of the budget."
  value       = aws_budgets_budget.this.name
}

output "type" {
  description = "The type of the budget."
  value       = aws_budgets_budget.this.budget_type
}

output "time_unit" {
  description = "The length of time until the budget resets the actual and forecasted cost or usage."
  value       = aws_budgets_budget.this.time_unit
}

output "period" {
  description = <<EOF
  The period of time which is covered by the budget.
    `start` - The start of the period in UTC.
    `end` - The end of the period in UTC.
  EOF
  value = {
    start = aws_budgets_budget.this.time_period_start
    end   = aws_budgets_budget.this.time_period_end
  }
}

output "limit" {
  description = <<EOF
  The current limit of the budget.
    `amount` - The amount of the cost or usage which the budget tracks.
    `unit` - The unit of measurement of `amount`.
  EOF
  value = {
    amount = aws_budgets_budget.this.limit_amount
    unit   = aws_budgets_budget.this.limit_unit
  }
}

output "planned_limits" {
  description = "A list of the planned limits of the budget for the upcoming periods."
  value = [
    for limit in aws_budgets_budget.this.planned_limit : {
      start  = limit.start_time
      amount = limit.amount
      unit   = limit.unit
    }
  ]
}

output "auto_adjust" {
  description = <<EOF
  The configuration to adjust the limit of the budget automatically.
    `type` - The basis of the limit adjustment.
    `lookback_periods` - The number of the past periods which are averaged to adjust the limit.
    `last_adjusted_at` - The last time when the limit was adjusted.
  EOF
  value = (length(aws_budgets_budget.this.auto_adjust_data) > 0
    ? {
      type             = aws_budgets_budget.this.auto_adjust_data[0].auto_adjust_type
      lookback_periods = one(aws_budgets_budget.this.auto_adjust_data[0].historical_options[*].budget_adjustment_period)
      last_adjusted_at = aws_budgets_budget.this.auto_adjust_data[0].last_auto_adjust_time
    }
    : null
  )
}

output "metric" {
  description = "The metric to aggregate the cost or usage of the budget with."
  value = (length(coalesce(aws_budgets_budget.this.metrics, [])) > 0
    ? {
      for k, v in local.metrics :
      v => k
    }[aws_budgets_budget.this.metrics[0]]
    : null
  )
}

output "filter" {
  description = "The configuration to filter the cost or usage which the budget tracks."
  value       = var.filter
}

output "billing_view" {
  description = "The ARN of the billing view which the budget tracks. `null` if the budget tracks the primary billing view of the account."
  value = (aws_budgets_budget.this.billing_view_arn != ""
    ? aws_budgets_budget.this.billing_view_arn
    : null
  )
}

output "notifications" {
  description = "A list of notifications of the budget."
  value = [
    for notification in aws_budgets_budget.this.notification : {
      type           = notification.notification_type
      comparison     = notification.comparison_operator
      threshold      = notification.threshold
      threshold_type = notification.threshold_type
      emails         = notification.subscriber_email_addresses
      sns_topic      = one(notification.subscriber_sns_topic_arns)
    }
  ]
}

output "actions" {
  description = "A map of budget actions of the budget, keyed by the name of each action."
  value = {
    for name, action in aws_budgets_budget_action.this :
    name => {
      id                = action.action_id
      arn               = action.arn
      type              = action.action_type
      status            = action.status
      approval          = action.approval_model
      notification_type = action.notification_type
      threshold         = action.action_threshold[0].action_threshold_value
      threshold_type    = action.action_threshold[0].action_threshold_type
    }
  }
}

output "execution_role" {
  description = <<EOF
  The IAM role which AWS Budgets assumes to run and to reverse the budget actions. `null` if there is no action.
    `arn` - The ARN of the IAM role.
    `name` - The name of the IAM role. Only available for the default execution role which is created by this module.
  EOF
  value = (length(var.actions) > 0
    ? {
      arn  = local.execution_role
      name = one(module.execution_role[*].name)
    }
    : null
  )
}

output "service_catalog_associations" {
  description = "A map of the associations of the budget with AWS Service Catalog portfolios or products, keyed by the name of each association."
  value = {
    for name, association in aws_servicecatalog_budget_resource_association.this :
    name => {
      id       = association.id
      region   = association.region
      resource = association.resource_id
    }
  }
}

output "resource_group" {
  description = "The resource group created to manage resources in this module."
  value = merge(
    {
      enabled = var.resource_group.enabled && var.module_tags_enabled
    },
    (var.resource_group.enabled && var.module_tags_enabled
      ? {
        arn  = module.resource_group[0].arn
        name = module.resource_group[0].name
      }
      : {}
    )
  )
}
