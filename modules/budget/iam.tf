locals {
  # INFO: The execution role is used by all actions, so the default execution role is created
  # only when an action exists. The condition only depends on the values which are known at
  # plan time, so that the actions can refer to the resources of the same configuration.
  default_execution_role_enabled = (var.default_execution_role.enabled
    && length(var.actions) > 0
  )

  execution_role = (local.default_execution_role_enabled
    ? one(module.execution_role[*].arn)
    : var.execution_role
  )
}

data "aws_caller_identity" "this" {
  count = local.default_execution_role_enabled ? 1 : 0
}

data "aws_partition" "this" {
  count = local.default_execution_role_enabled ? 1 : 0
}

locals {
  account_id = one(data.aws_caller_identity.this[*].account_id)
  partition  = one(data.aws_partition.this[*].partition)
  dns_suffix = one(data.aws_partition.this[*].dns_suffix)

  execution_role_policy_actions = (local.default_execution_role_enabled
    ? var.actions
    : []
  )
}


###################################################
# IAM Policy for Budget Actions
###################################################

# INFO: The permissions follow the policies which AWS documents for budget actions, scoped
# down to the policies, principals, targets and instances of the declared actions. AWS Budgets
# uses the execution role both to run and to reverse an action, so the attach and detach (or
# stop and start) permissions are granted together.
# - https://docs.aws.amazon.com/cost-management/latest/userguide/billing-example-policies.html#example-budgets-IAM-SCP
# - https://docs.aws.amazon.com/cost-management/latest/userguide/billing-example-policies.html#example-budgets-applySCP
# - https://docs.aws.amazon.com/aws-managed-policy/latest/reference/AWSBudgetsActions_RolePolicyForResourceAdministrationWithSSM.html
locals {
  # INFO: The ARN of an IAM principal includes its path, so each name matches both with and
  # without a path. `iam:PolicyARN` restricts the principals to the declared IAM policy.
  execution_role_iam_statements = [
    for idx, action in local.execution_role_policy_actions : {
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

  # INFO: The organization resources are owned by the management account, which is the only
  # account that can apply SCPs. The organization ID is matched with a wildcard.
  execution_role_scp_statements = [
    for idx, action in local.execution_role_policy_actions : {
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

  # INFO: AWS Budgets stops (and starts to reverse) the instances with the AWS owned automation
  # documents of AWS Systems Manager, which call EC2 and RDS on behalf of the execution role.
  execution_role_ssm_documents = {
    "STOP_EC2_INSTANCES" = ["AWS-StartEC2Instance", "AWS-StopEC2Instance"]
    "STOP_RDS_INSTANCES" = ["AWS-StartRdsInstance", "AWS-StopRdsInstance"]
  }
  execution_role_ssm_statements = flatten([
    for idx, action in local.execution_role_policy_actions : [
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

  # INFO: The confused deputy prevention follows the trust policy which AWS documents for
  # budget actions, with the service principal of the provider acceptance tests.
  execution_role_trusted_service_policies = (local.default_execution_role_enabled
    ? [
      {
        services = ["budgets.${local.dns_suffix}"]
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
    : []
  )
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

  trusted_service_policies = local.execution_role_trusted_service_policies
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
