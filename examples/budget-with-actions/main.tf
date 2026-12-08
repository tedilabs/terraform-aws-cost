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

  name      = "budget-example-with-actions"
  type      = "COST"
  time_unit = "MONTHLY"

  limit = {
    amount = 500
    unit   = "USD"
  }


  ## Scope
  metric = "UNBLENDED_COST"
  filter = {
    dimensions = [
      {
        key    = "SERVICE"
        values = ["Amazon Elastic Compute Cloud - Compute"]
      },
      {
        key     = "RECORD_TYPE"
        values  = ["Credit", "Refund"]
        negated = true
      },
    ]
  }


  ## Notifications
  notifications = [
    {
      type      = "FORECASTED"
      threshold = 100
      emails    = ["finops@example.com"]
    },
  ]


  ## Actions
  actions = [
    {
      name      = "deny-ec2-run-instances"
      type      = "APPLY_IAM_POLICY"
      approval  = "MANUAL"
      threshold = 100

      iam = {
        policy = module.policy.arn
        groups = [module.group.name]
      }

      emails = ["finops@example.com"]
    },
  ]

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}


###################################################
# IAM Policy & Group
###################################################

module "policy" {
  source  = "tedilabs/account/aws//modules/iam-policy"
  version = "~> 0.34.0"

  name = "budget-example-with-actions-deny-ec2"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "DenyEc2RunInstances"
        Effect   = "Deny"
        Action   = ["ec2:RunInstances"]
        Resource = ["*"]
      },
    ]
  })

  tags = {
    "project" = "terraform-aws-cost-examples"
  }
}

module "group" {
  source  = "tedilabs/account/aws//modules/iam-group"
  version = "~> 0.34.0"

  name = "budget-example-with-actions-developers"
}
