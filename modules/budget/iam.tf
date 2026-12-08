data "aws_caller_identity" "this" {}
data "aws_partition" "this" {}

locals {
  account_id = data.aws_caller_identity.this.account_id
  partition  = data.aws_partition.this.partition

  default_execution_role_enabled = var.default_execution_role.enabled && length(var.actions) > 0
  execution_role = (local.default_execution_role_enabled
    ? one(module.execution_role[*].arn)
    : var.execution_role
  )
}


###################################################
# IAM Policy for Budget Actions
###################################################

# INFO: https://docs.aws.amazon.com/cost-management/latest/userguide/billing-example-policies.html#example-budgets-applySCP
# INFO: https://docs.aws.amazon.com/aws-managed-policy/latest/reference/AWSBudgetsActions_RolePolicyForResourceAdministrationWithSSM.html
locals {
  execution_role_iam_statements = [
    for idx, action in var.actions : {
      Sid    = "ApplyIamPolicy${idx}"
      Effect = "Allow"
      Action = concat(
        length(action.iam.groups) > 0 ? ["iam:AttachGroupPolicy", "iam:DetachGroupPolicy"] : [],
        length(action.iam.roles) > 0 ? ["iam:AttachRolePolicy", "iam:DetachRolePolicy"] : [],
        length(action.iam.users) > 0 ? ["iam:AttachUserPolicy", "iam:DetachUserPolicy"] : [],
      )
      Resource = flatten(concat(
        [
          for group in action.iam.groups : [
            "arn:${local.partition}:iam::${local.account_id}:group/${group}",
            "arn:${local.partition}:iam::${local.account_id}:group/*/${group}",
          ]
        ],
        [
          for role in action.iam.roles : [
            "arn:${local.partition}:iam::${local.account_id}:role/${role}",
            "arn:${local.partition}:iam::${local.account_id}:role/*/${role}",
          ]
        ],
        [
          for user in action.iam.users : [
            "arn:${local.partition}:iam::${local.account_id}:user/${user}",
            "arn:${local.partition}:iam::${local.account_id}:user/*/${user}",
          ]
        ],
      ))
      Condition = {
        ArnEquals = {
          "iam:PolicyARN" = [action.iam.policy]
        }
      }
    }
    if action.type == "APPLY_IAM_POLICY"
  ]

  execution_role_scp_statements = [
    for idx, action in var.actions : {
      Sid    = "ApplyScpPolicy${idx}"
      Effect = "Allow"
      Action = [
        "organizations:AttachPolicy",
        "organizations:DetachPolicy",
      ]
      Resource = concat(
        ["arn:${local.partition}:organizations::${local.account_id}:policy/o-*/service_control_policy/${action.scp.policy}"],
        [
          for target in action.scp.targets :
          (startswith(target, "ou-")
            ? "arn:${local.partition}:organizations::${local.account_id}:ou/o-*/${target}"
            : (startswith(target, "r-")
              ? "arn:${local.partition}:organizations::${local.account_id}:root/o-*/${target}"
              : "arn:${local.partition}:organizations::${local.account_id}:account/o-*/${target}"
            )
          )
        ],
      )
    }
    if action.type == "APPLY_SCP_POLICY"
  ]

  execution_role_ssm_documents = {
    "STOP_EC2_INSTANCES" = ["AWS-StartEC2Instance", "AWS-StopEC2Instance"]
    "STOP_RDS_INSTANCES" = ["AWS-StartRdsInstance", "AWS-StopRdsInstance"]
  }
  execution_role_ssm_statements = flatten([
    for idx, action in var.actions : [
      {
        Sid    = "StartAutomation${idx}"
        Effect = "Allow"
        Action = ["ssm:StartAutomationExecution"]
        Resource = concat(
          [
            for document in local.execution_role_ssm_documents[action.ssm.action] :
            "arn:${local.partition}:ssm:*:*:document/${document}"
          ],
          [
            for document in local.execution_role_ssm_documents[action.ssm.action] :
            "arn:${local.partition}:ssm:*:*:automation-definition/${document}:*"
          ],
          ["arn:${local.partition}:ssm:*:*:automation-execution/*"],
        )
      },
      {
        Sid    = "StartStopInstances${idx}"
        Effect = "Allow"
        Action = (action.ssm.action == "STOP_EC2_INSTANCES"
          ? ["ec2:StartInstances", "ec2:StopInstances"]
          : ["rds:StartDBInstance", "rds:StopDBInstance"]
        )
        Resource = [
          for instance in action.ssm.instances :
          (action.ssm.action == "STOP_EC2_INSTANCES"
            ? "arn:${local.partition}:ec2:${action.ssm.region}:${local.account_id}:instance/${instance}"
            : "arn:${local.partition}:rds:${action.ssm.region}:${local.account_id}:db:${instance}"
          )
        ]
        Condition = {
          "ForAnyValue:StringEquals" = {
            "aws:CalledVia" = ["ssm.amazonaws.com"]
          }
        }
      },
      {
        Sid    = "DescribeInstances${idx}"
        Effect = "Allow"
        Action = (action.ssm.action == "STOP_EC2_INSTANCES"
          ? ["ec2:DescribeInstanceStatus"]
          : ["rds:DescribeDBInstances"]
        )
        Resource = ["*"]
        Condition = {
          "ForAnyValue:StringEquals" = {
            "aws:CalledVia" = ["ssm.amazonaws.com"]
          }
        }
      },
    ]
    if action.type == "RUN_SSM_DOCUMENTS"
  ])

  execution_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      local.execution_role_iam_statements,
      local.execution_role_scp_statements,
      local.execution_role_ssm_statements,
    )
  })
}


###################################################
# IAM Role for Budget Actions
###################################################

module "execution_role" {
  count = local.default_execution_role_enabled ? 1 : 0

  source  = "tedilabs/account/aws//modules/iam-role"
  version = "~> 0.34.0"

  name = coalesce(
    var.default_execution_role.name,
    substr(replace("budget-${local.metadata.name}-execution", "/[^a-zA-Z0-9+=,.@_-]/", "-"), 0, 64),
  )
  path        = var.default_execution_role.path
  description = var.default_execution_role.description

  trusted_service_policies = [
    {
      services = ["budgets.amazonaws.com"]
      conditions = [
        {
          key       = "aws:SourceAccount"
          condition = "StringEquals"
          values    = [local.account_id]
        },
        {
          key       = "aws:SourceArn"
          condition = "ArnLike"
          values    = ["arn:${local.partition}:budgets::${local.account_id}:budget/*"]
        },
      ]
    },
  ]
  trusted_session_tagging = {
    enabled = false
  }
  trusted_session_context = {
    enabled = false
  }
  trusted_source_identity = {
    enabled = false
  }

  policies = var.default_execution_role.policies
  inline_policies = merge(
    {
      "budget-actions" = local.execution_role_policy
    },
    var.default_execution_role.inline_policies,
  )

  permissions_boundary = var.default_execution_role.permissions_boundary

  force_detach_policies = true
  resource_group = {
    enabled = false
  }
  module_tags_enabled = false

  tags = merge(
    local.module_tags,
    var.tags,
  )

  telemetry = {
    enabled = false
  }
}
