mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition = "aws"
    }
  }
}

mock_provider "telemetry" {}

variables {
  name    = "delivery-test"
  table   = "COST_AND_USAGE_REPORT"
  columns = ["line_item_unblended_cost"]
  delivery_s3_bucket = {
    name       = "data-export-bucket"
    key_prefix = "data-exports"
    region     = "us-east-1"
  }
  telemetry = {
    enabled = false
  }
  resource_group = {
    enabled = false
  }
}

run "default_compression_format" {
  command = plan
  assert {
    condition = (
      aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].format == "TEXT_OR_CSV"
      && aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].compression == "GZIP"
    )
    error_message = "The default `GZIP` must be rendered as `TEXT_OR_CSV` format with `GZIP` compression."
  }
  assert {
    condition     = output.compression_format == "GZIP"
    error_message = "The `compression_format` output must map the compression back to `GZIP`."
  }
  assert {
    condition = (
      aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_bucket == "data-export-bucket"
      && aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_prefix == "data-exports"
      && aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_region == "us-east-1"
    )
    error_message = "`delivery_s3_bucket` must be passed unchanged."
  }
}

run "zip_compression_format" {
  command = plan
  variables {
    compression_format = "ZIP"
  }
  assert {
    condition = (
      aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].format == "TEXT_OR_CSV"
      && aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].compression == "ZIP"
    )
    error_message = "`ZIP` must be rendered as `TEXT_OR_CSV` format with `ZIP` compression."
  }
  assert {
    condition     = output.compression_format == "ZIP"
    error_message = "The `compression_format` output must map the compression back to `ZIP`."
  }
}

run "parquet_compression_format" {
  command = plan
  variables {
    compression_format = "PARQUET"
  }
  assert {
    condition = (
      aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].format == "PARQUET"
      && aws_bcmdataexports_export.this.export[0].destination_configurations[0].s3_destination[0].s3_output_configurations[0].compression == "PARQUET"
    )
    error_message = "`PARQUET` must be rendered as `PARQUET` format with `PARQUET` compression."
  }
  assert {
    condition     = output.compression_format == "PARQUET"
    error_message = "The `compression_format` output must map the compression back to `PARQUET`."
  }
}


###################################################
# Delivery S3 Bucket Validation
###################################################

run "reject_empty_bucket_name" {
  command = plan
  variables {
    delivery_s3_bucket = {
      name   = ""
      region = "us-east-1"
    }
  }
  expect_failures = [var.delivery_s3_bucket]
}

run "reject_empty_bucket_region" {
  command = plan
  variables {
    delivery_s3_bucket = {
      name   = "data-export-bucket"
      region = ""
    }
  }
  expect_failures = [var.delivery_s3_bucket]
}
