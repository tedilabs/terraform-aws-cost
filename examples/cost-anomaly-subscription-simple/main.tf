provider "aws" {
  region = "us-east-1"
}


###################################################
# Cost Monitor for Cost Anomaly Detection
###################################################

# INFO: An AWS account can have only one AWS managed monitor for AWS services.
# If the account already has one (e.g. the default monitor which AWS creates
# for standalone or management accounts when Cost Explorer is enabled), use the
# ARN of the existing monitor instead.
resource "aws_ce_anomaly_monitor" "this" {
  name              = "cost-anomaly-subscription-example"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}


###################################################
# Alert Subscriptions for Cost Anomaly Detection
###################################################

module "daily_summary" {
  source = "../../modules/cost-anomaly-subscription"
  # source  = "tedilabs/cost/aws//modules/cost-anomaly-subscription"
  # version = "~> 0.4.0"

  name      = "cost-anomaly-subscription-example-daily"
  frequency = "DAILY"

  monitors = [
    aws_ce_anomaly_monitor.this.arn,
  ]

  emails = ["finops@example.com"]

  threshold = {
    absolute   = 100
    percentage = 40
    operator   = "AND"
  }

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}

module "immediate_alert" {
  source = "../../modules/cost-anomaly-subscription"
  # source  = "tedilabs/cost/aws//modules/cost-anomaly-subscription"
  # version = "~> 0.4.0"

  name      = "cost-anomaly-subscription-example-immediate"
  frequency = "IMMEDIATE"

  monitors = [
    aws_ce_anomaly_monitor.this.arn,
  ]

  sns_topic = aws_sns_topic.this.arn

  threshold = {
    absolute = 1000
  }

  tags = {
    "project" = "terraform-aws-cost-examples"
  }

  depends_on = [
    aws_sns_topic_policy.this,
  ]
}


###################################################
# SNS Topic for Immediate Alerts
###################################################

data "aws_caller_identity" "this" {}

# INFO: To encrypt the topic with SSE-KMS, use a KMS key whose key policy
# allows the `costalerts.amazonaws.com` service principal to use
# `kms:GenerateDataKey*` and `kms:Decrypt`.
resource "aws_sns_topic" "this" {
  name = "cost-anomaly-subscription-example"

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}

# Allow AWS Cost Anomaly Detection to publish alerts of this account only.
resource "aws_sns_topic_policy" "this" {
  arn = aws_sns_topic.this.arn

  policy = jsonencode(yamldecode(<<EOF
    Version: "2012-10-17"
    Statement:
    - Sid: "AWSAnomalyDetectionSNSPublishingPermissions"
      Effect: "Allow"
      Principal:
        Service: "costalerts.amazonaws.com"
      Action: "SNS:Publish"
      Resource: "${aws_sns_topic.this.arn}"
      Condition:
        StringEquals:
          "aws:SourceAccount": "${data.aws_caller_identity.this.account_id}"
  EOF
  ))
}
