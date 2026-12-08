output "arn" {
  description = "The ARN of the data export."
  value       = aws_bcmdataexports_export.this.arn
}

output "id" {
  description = "The ID of the data export. Same as `arn`."
  value       = aws_bcmdataexports_export.this.arn
}

output "name" {
  description = "The name of the data export."
  value       = aws_bcmdataexports_export.this.export[0].name
}

output "description" {
  description = "The description of the data export."
  value       = aws_bcmdataexports_export.this.export[0].description
}

output "table" {
  description = "The name of the table which the data export queries."
  value       = var.table
}

output "columns" {
  description = "The list of the column names which the data export selects from the table."
  value       = var.columns
}

output "query" {
  description = "The SQL query statement of the data export."
  value       = aws_bcmdataexports_export.this.export[0].data_query[0].query_statement
}

output "table_configurations" {
  description = "The table configurations of the data export, keyed by the table name."
  value       = aws_bcmdataexports_export.this.export[0].data_query[0].table_configurations
}

output "billing_view" {
  description = "The ARN of the billing view which the data export is based on. Only set when `table` is `COST_AND_USAGE_REPORT`."
  value       = local.billing_view
}

output "delivery_s3_bucket" {
  description = <<EOF
  The configuration of the S3 bucket where AWS delivers the data export.
    `name` - The name of the S3 bucket where AWS delivers the data export.
    `key_prefix` - The key prefix that AWS adds to the path of the data export when AWS delivers the data export.
    `region` - The region of the S3 bucket where AWS delivers the data export.
  EOF
  value = {
    name       = aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_bucket
    key_prefix = aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_prefix
    region     = aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_region
  }
}

output "compression_format" {
  description = "The compression type and file format of the data export."
  value = {
    for k, v in local.compression_formats :
    v.compression => k
  }[aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].compression]
}

output "versioning_strategy" {
  description = "Whether AWS overwrites the previous version of the data export or delivers the data export in addition to the previous versions."
  value       = aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].overwrite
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
