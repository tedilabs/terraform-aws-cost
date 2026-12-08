provider "aws" {
  region = "us-east-1"
}


###################################################
# Cost Anomaly Monitor (AWS Managed)
###################################################

# INFO: Each account can have only one AWS managed monitor for the `SERVICE`
# dimension. Import the monitor if AWS already created it for the account.
module "aws_services_monitor" {
  source = "../../modules/cost-anomaly-monitor"
  # source  = "tedilabs/cost/aws//modules/cost-anomaly-monitor"
  # version = "~> 0.4.0"

  name = "cost-anomaly-monitor-example-aws-services"

  type      = "AWS_MANAGED"
  dimension = "SERVICE"

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}


###################################################
# Cost Anomaly Monitor (Customer Managed)
###################################################

# INFO: Customer managed monitors can only be created in the management account.
module "team_monitor" {
  source = "../../modules/cost-anomaly-monitor"
  # source  = "tedilabs/cost/aws//modules/cost-anomaly-monitor"
  # version = "~> 0.4.0"

  name = "cost-anomaly-monitor-example-team"

  type = "CUSTOMER_MANAGED"
  specification = {
    tags = {
      key    = "Team"
      values = ["platform", "data"]
    }
  }

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}
