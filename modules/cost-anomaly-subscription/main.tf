locals {
  metadata = {
    package = "terraform-aws-cost"
    version = trimspace(file("${path.module}/../../VERSION"))
    module  = basename(path.module)
    name    = var.name
  }
  module_tags = var.module_tags_enabled ? {
    "module.terraform.io/package"   = local.metadata.package
    "module.terraform.io/version"   = local.metadata.version
    "module.terraform.io/name"      = local.metadata.module
    "module.terraform.io/full-name" = "${local.metadata.package}/${local.metadata.module}"
    "module.terraform.io/instance"  = local.metadata.name
  } : {}
}

locals {
  threshold_dimensions = {
    "absolute"   = "ANOMALY_TOTAL_IMPACT_ABSOLUTE"
    "percentage" = "ANOMALY_TOTAL_IMPACT_PERCENTAGE"
  }
  thresholds = {
    for type, dimension in local.threshold_dimensions :
    dimension => tostring(var.threshold[type])
    if var.threshold[type] != null
  }
}


###################################################
# Alert Subscription for Cost Anomaly Detection
###################################################

# INFO: Not supported attributes
# - `account_id`
resource "aws_ce_anomaly_subscription" "this" {
  name             = var.name
  monitor_arn_list = var.monitors
  frequency        = var.frequency

  ## Subscribers
  dynamic "subscriber" {
    for_each = var.emails

    content {
      type    = "EMAIL"
      address = subscriber.value
    }
  }
  dynamic "subscriber" {
    for_each = var.sns_topic != null ? [var.sns_topic] : []

    content {
      type    = "SNS"
      address = subscriber.value
    }
  }

  ## Threshold
  threshold_expression {
    dynamic "dimension" {
      for_each = length(local.thresholds) == 1 ? local.thresholds : {}

      content {
        key           = dimension.key
        match_options = ["GREATER_THAN_OR_EQUAL"]
        values        = [dimension.value]
      }
    }
    dynamic "and" {
      for_each = (length(local.thresholds) > 1 && var.threshold.operator == "AND"
        ? local.thresholds
        : {}
      )
      iterator = threshold

      content {
        dimension {
          key           = threshold.key
          match_options = ["GREATER_THAN_OR_EQUAL"]
          values        = [threshold.value]
        }
      }
    }
    dynamic "or" {
      for_each = (length(local.thresholds) > 1 && var.threshold.operator == "OR"
        ? local.thresholds
        : {}
      )
      iterator = threshold

      content {
        dimension {
          key           = threshold.key
          match_options = ["GREATER_THAN_OR_EQUAL"]
          values        = [threshold.value]
        }
      }
    }
  }

  tags = merge(
    {
      "Name" = local.metadata.name
    },
    local.module_tags,
    var.tags,
  )
}
