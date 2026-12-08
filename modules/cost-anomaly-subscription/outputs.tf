output "id" {
  description = "The ID of the alert subscription. Same as `arn`."
  value       = aws_ce_anomaly_subscription.this.id
}

output "arn" {
  description = "The ARN of the alert subscription."
  value       = aws_ce_anomaly_subscription.this.arn
}

output "name" {
  description = "The name of the alert subscription."
  value       = aws_ce_anomaly_subscription.this.name
}

output "monitors" {
  description = "A list of the ARNs of the cost monitors associated with the alert subscription."
  value       = aws_ce_anomaly_subscription.this.monitor_arn_list
}

output "frequency" {
  description = "The frequency that anomaly notifications are sent."
  value       = aws_ce_anomaly_subscription.this.frequency
}

output "emails" {
  description = "A set of email addresses to notify."
  value = toset([
    for subscriber in aws_ce_anomaly_subscription.this.subscriber :
    subscriber.address
    if subscriber.type == "EMAIL"
  ])
}

output "sns_topic" {
  description = "The ARN of the Amazon SNS topic to notify."
  value = one([
    for subscriber in aws_ce_anomaly_subscription.this.subscriber :
    subscriber.address
    if subscriber.type == "SNS"
  ])
}

locals {
  output_threshold_expression = one(aws_ce_anomaly_subscription.this.threshold_expression)
  output_thresholds = {
    for dimension in flatten([
      local.output_threshold_expression.dimension,
      [for expression in local.output_threshold_expression.and : expression.dimension],
      [for expression in local.output_threshold_expression.or : expression.dimension],
    ]) :
    {
      for type, key in local.threshold_dimensions :
      key => type
    }[dimension.key] => tonumber(one(dimension.values))
  }
}

output "threshold" {
  description = <<EOF
  The configuration of the threshold for the anomalies to notify.
    `absolute` - The threshold for the total cost impact of the anomaly in dollars.
    `percentage` - The threshold for the total impact percentage of the anomaly.
    `operator` - The logical operator to combine `absolute` and `percentage` thresholds. `null` if only one of them is specified.
  EOF
  value = {
    absolute   = lookup(local.output_thresholds, "absolute", null)
    percentage = lookup(local.output_thresholds, "percentage", null)
    operator = (length(local.output_threshold_expression.and) > 0
      ? "AND"
      : (length(local.output_threshold_expression.or) > 0
        ? "OR"
        : null
      )
    )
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
