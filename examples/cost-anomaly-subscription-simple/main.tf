provider "aws" {
  region = "us-east-1"
}


###################################################
# Cost Monitor for Cost Anomaly Detection
###################################################

# INFO: Each account can have only one AWS managed monitor for the `SERVICE` dimension.
resource "aws_ce_anomaly_monitor" "this" {
  name              = "cost-anomaly-subscription-example"
  monitor_type      = "DIMENSIONAL"
  monitor_dimension = "SERVICE"

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}


###################################################
# Alert Subscription for Cost Anomaly Detection
###################################################

module "alert_subscription" {
  source = "../../modules/cost-anomaly-subscription"
  # source  = "tedilabs/cost/aws//modules/cost-anomaly-subscription"
  # version = "~> 0.4.0"

  name = "cost-anomaly-subscription-example-daily"
  monitors = [
    aws_ce_anomaly_monitor.this.arn,
  ]
  frequency = "DAILY"
  emails    = ["finops@example.com"]

  threshold = {
    absolute   = 100
    percentage = 40
    operator   = "AND"
  }

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}
