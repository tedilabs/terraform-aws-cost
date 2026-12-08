provider "aws" {
  region = "us-east-1"
}


###################################################
# Budget
###################################################

module "budget" {
  source = "../../modules/budget"
  # source  = "tedilabs/cost/aws//modules/budget"
  # version = "~> 0.4.0"

  name      = "budget-example-monthly-cost"
  type      = "COST"
  time_unit = "MONTHLY"


  ## Limit
  limit = {
    amount = 1000
    unit   = "USD"
  }


  ## Notifications
  notifications = [
    {
      type           = "ACTUAL"
      threshold      = 80
      threshold_type = "PERCENTAGE"
      emails         = ["finops@example.com"]
    },
    {
      type           = "FORECASTED"
      threshold      = 100
      threshold_type = "PERCENTAGE"
      emails         = ["finops@example.com"]
    },
  ]

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}
