###################################################
# Associations with Service Catalog Portfolios / Products
###################################################

resource "aws_servicecatalog_budget_resource_association" "this" {
  for_each = {
    for association in var.service_catalog_associations :
    association.name => association
  }

  region = each.value.region

  budget_name = aws_budgets_budget.this.name
  resource_id = each.value.resource
}
