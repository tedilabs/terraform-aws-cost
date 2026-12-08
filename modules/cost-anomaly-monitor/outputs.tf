output "id" {
  description = "The ID of the cost monitor. Same as `arn`."
  value       = aws_ce_anomaly_monitor.this.id
}

output "arn" {
  description = "The ARN of the cost monitor."
  value       = aws_ce_anomaly_monitor.this.arn
}

output "name" {
  description = "The name of the cost monitor."
  value       = aws_ce_anomaly_monitor.this.name
}

output "type" {
  description = "The type of the cost monitor."
  value = {
    for k, v in local.types :
    v => k
  }[aws_ce_anomaly_monitor.this.monitor_type]
}

output "dimension" {
  description = "The dimension that the AWS managed monitor analyzes. `null` if `type` is `CUSTOMER_MANAGED`."
  value = (aws_ce_anomaly_monitor.this.monitor_type == local.types["AWS_MANAGED"]
    ? aws_ce_anomaly_monitor.this.monitor_dimension
    : null
  )
}

locals {
  specification_output = try(jsondecode(aws_ce_anomaly_monitor.this.monitor_specification), null)
}

output "specification" {
  description = <<EOF
  The specification of the values that the customer managed monitor tracks in aggregate. `null` if `type` is `AWS_MANAGED`.
    `linked_accounts` - A set of the member account IDs to track.
    `tags` - The configuration of the cost allocation tag values to track.
      `key` - The key of the cost allocation tag.
      `values` - A set of the tag values to track.
    `cost_categories` - The configuration of the cost category value to track.
      `key` - The name of the cost category.
      `values` - A set of the cost category values to track.
  EOF
  value = (local.specification_output != null
    ? {
      linked_accounts = try(toset(local.specification_output.Dimensions.Values), null)
      tags = try({
        key    = local.specification_output.Tags.Key
        values = toset(local.specification_output.Tags.Values)
      }, null)
      cost_categories = try({
        key    = local.specification_output.CostCategories.Key
        values = toset(local.specification_output.CostCategories.Values)
      }, null)
    }
    : null
  )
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
