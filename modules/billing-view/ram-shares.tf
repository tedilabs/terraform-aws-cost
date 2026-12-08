locals {
  ram_share_name_prefix = join(".", [
    "billing",
    "view",
    replace(var.name, "/[^a-zA-Z0-9_\\.-]/", "-"),
  ])
}


###################################################
# Resource Sharing by RAM (Resource Access Manager)
###################################################

module "share" {
  source  = "tedilabs/organization/aws//modules/ram-share"
  version = "~> 0.9.0"

  for_each = {
    for share in var.shares :
    share.name => share
  }

  # INFO: A resource share with global resources can only be created in `us-east-1`.
  region = "us-east-1"

  name = "${local.ram_share_name_prefix}.${each.key}"

  # INFO: A static key keeps the resource association when the view is renamed in place.
  resources = {
    "billing-view" = aws_billing_view.this.arn
  }
  permissions = each.value.permissions

  external_principals_allowed = each.value.external_principals_allowed
  principals                  = each.value.principals

  resource_group = {
    enabled = false
  }
  module_tags_enabled = false

  tags = merge(
    local.module_tags,
    var.tags,
    each.value.tags,
  )

  telemetry = {
    enabled = false
  }
}
