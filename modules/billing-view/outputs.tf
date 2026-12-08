output "id" {
  description = "The ID of the custom billing view. Same as `arn`, because a billing view is identified by its ARN."
  value       = aws_billing_view.this.arn
}

output "arn" {
  description = "The ARN of the custom billing view."
  value       = aws_billing_view.this.arn
}

output "name" {
  description = "The name of the custom billing view."
  value       = aws_billing_view.this.name
}

output "description" {
  description = "The description of the custom billing view."
  value       = aws_billing_view.this.description
}

output "owner_account_id" {
  description = "The ID of the AWS account that owns the custom billing view."
  value       = aws_billing_view.this.owner_account_id
}

output "source_views" {
  description = "A list of ARNs of the billing views used as the data source for the custom billing view."
  value       = aws_billing_view.this.source_views
}

output "filter" {
  description = <<EOF
  The configuration to filter the cost management data of the source views that the custom billing view contains.
    `linked_accounts` - A set of AWS account IDs whose cost management data the custom billing view contains.
    `tags` - The configuration of the cost allocation tag whose cost management data the custom billing view contains.
      `key` - The key of the cost allocation tag.
      `values` - A set of values of the cost allocation tag.
    `time_range` - The configuration of the time range of the cost management data that the custom billing view contains.
      `start` - The inclusive start date of the time range.
      `end` - The inclusive end date of the time range.
  EOF
  value = {
    linked_accounts = toset(flatten(aws_billing_view.this.data_filter_expression[*].dimensions[*].values))
    tags = one([
      for tag in flatten(aws_billing_view.this.data_filter_expression[*].tags) : {
        key    = tag.key
        values = toset(tag.values)
      }
    ])
    time_range = one([
      for time_range in flatten(aws_billing_view.this.data_filter_expression[*].time_range) : {
        start = time_range.begin_date_inclusive
        end   = time_range.end_date_inclusive
      }
    ])
  }
}

output "created_at" {
  description = "The time when the custom billing view was created."
  value       = aws_billing_view.this.created_at
}

output "updated_at" {
  description = "The time when the custom billing view was last updated."
  value       = aws_billing_view.this.updated_at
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

output "sharing" {
  description = <<EOF
  The configuration for sharing of the custom billing view.
    `status` - An indication of whether the custom billing view is shared with other AWS accounts. Sharing is configured through AWS RAM (Resource Access Manager). Values are `NOT_SHARED` and `SHARED_BY_ME`.
    `shares` - The list of resource shares via RAM (Resource Access Manager).
  EOF
  value = {
    status = length(module.share) > 0 ? "SHARED_BY_ME" : "NOT_SHARED"
    shares = module.share
  }
}
