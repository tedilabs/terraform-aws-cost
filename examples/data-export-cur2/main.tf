provider "aws" {
  region = "us-east-1"
}

data "aws_partition" "this" {}

data "aws_caller_identity" "this" {}

locals {
  partition  = data.aws_partition.this.partition
  account_id = data.aws_caller_identity.this.account_id
}


###################################################
# Data Export (CUR 2.0)
###################################################

module "data_export" {
  source = "../../modules/data-export"
  # source  = "tedilabs/cost/aws//modules/data-export"
  # version = "~> 0.4.0"

  name = "data-export-example-cur2"


  ## Content
  table = "COST_AND_USAGE_REPORT"
  columns = [
    "bill_billing_period_start_date",
    "bill_payer_account_id",
    "identity_line_item_id",
    "identity_time_interval",
    "line_item_line_item_type",
    "line_item_product_code",
    "line_item_resource_id",
    "line_item_unblended_cost",
    "line_item_usage_account_id",
    "line_item_usage_amount",
    "line_item_usage_start_date",
    "line_item_usage_type",
    "product_region_code",
  ]
  cur = {
    time_granularity  = "DAILY"
    resources_enabled = true
  }

  # Provide the billing view explicitly because of the module-level `depends_on`
  # below. Otherwise, the deferred lookup of the billing view replaces the export.
  billing_view = "arn:${local.partition}:billing::${local.account_id}:billingview/primary"


  ## Delivery Destination
  delivery_s3_bucket = {
    name       = module.bucket.name
    key_prefix = "data-exports"
    region     = "us-east-1"
  }


  ## Delivery Options
  compression_format  = "PARQUET"
  versioning_strategy = "OVERWRITE_REPORT"

  tags = {
    "project" = "terraform-aws-cost-examples"
  }

  # The bucket policy must exist before the data export is created.
  depends_on = [
    module.bucket.access_control,
  ]
}


###################################################
# S3 Bucket
###################################################

resource "random_string" "this" {
  length  = 32
  special = false
  numeric = false
  upper   = false
}

locals {
  bucket_name = "data-export-example-${random_string.this.id}"
}

module "bucket" {
  source  = "tedilabs/s3/aws//modules/bucket"
  version = "~> 0.4.0"

  name          = local.bucket_name
  force_destroy = true

  policy = jsonencode(yamldecode(<<EOF
    Version: "2012-10-17"
    Statement:
    - Sid: "EnableAWSDataExportsToWriteToS3"
      Effect: "Allow"
      Principal:
        Service: "bcm-data-exports.amazonaws.com"
      Action:
      - "s3:PutObject"
      Resource: "arn:${local.partition}:s3:::${local.bucket_name}/*"
      Condition:
        ArnLike:
          "aws:SourceArn": "arn:${local.partition}:bcm-data-exports:us-east-1:${local.account_id}:export/*"
        StringEquals:
          "aws:SourceAccount": "${local.account_id}"
  EOF
  ))

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}
