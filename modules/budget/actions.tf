###################################################
# Actions of Budget
###################################################

# INFO: Not supported attributes
# - `account_id`
resource "aws_budgets_budget_action" "this" {
  for_each = {
    for action in var.actions :
    action.name => action
  }

  budget_name = aws_budgets_budget.this.name

  action_type       = each.value.type
  approval_model    = each.value.approval
  notification_type = each.value.notification_type

  action_threshold {
    action_threshold_type  = each.value.threshold_type
    action_threshold_value = each.value.threshold
  }


  ## Definition
  definition {
    dynamic "iam_action_definition" {
      for_each = each.value.type == "APPLY_IAM_POLICY" ? [each.value.iam] : []
      iterator = iam

      content {
        policy_arn = iam.value.policy
        roles      = length(iam.value.roles) > 0 ? iam.value.roles : null
        groups     = length(iam.value.groups) > 0 ? iam.value.groups : null
        users      = length(iam.value.users) > 0 ? iam.value.users : null
      }
    }
    dynamic "scp_action_definition" {
      for_each = each.value.type == "APPLY_SCP_POLICY" ? [each.value.scp] : []
      iterator = scp

      content {
        policy_id  = scp.value.policy
        target_ids = scp.value.targets
      }
    }
    dynamic "ssm_action_definition" {
      for_each = each.value.type == "RUN_SSM_DOCUMENTS" ? [each.value.ssm] : []
      iterator = ssm

      content {
        action_sub_type = ssm.value.action
        region          = ssm.value.region
        instance_ids    = ssm.value.instances
      }
    }
  }


  ## Permissions
  execution_role_arn = local.execution_role


  ## Subscribers
  dynamic "subscriber" {
    for_each = each.value.emails

    content {
      subscription_type = "EMAIL"
      address           = subscriber.value
    }
  }
  dynamic "subscriber" {
    for_each = each.value.sns_topic != null ? [each.value.sns_topic] : []

    content {
      subscription_type = "SNS"
      address           = subscriber.value
    }
  }

  tags = merge(
    local.module_tags,
    var.tags,
    each.value.tags,
  )

  # INFO: The actions belong to the budget, so they are replaced together with the budget.
  lifecycle {
    replace_triggered_by = [
      terraform_data.replace_trigger,
    ]
  }
}
