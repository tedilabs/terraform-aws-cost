provider "aws" {
  region = "us-east-1"
}


###################################################
# Billing View
###################################################

module "billing_view" {
  source = "../../modules/billing-view"
  # source  = "tedilabs/cost/aws//modules/billing-view"
  # version = "~> 0.4.0"

  name        = "billing-view-example-simple"
  description = "Cost management data of the workload accounts."


  ## Filter
  filter = {
    linked_accounts = ["111111111111", "222222222222"]
  }


  ## Sharing (Optional)
  shares = [
    {
      name       = "finops"
      principals = ["333333333333"]
    },
  ]

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}
