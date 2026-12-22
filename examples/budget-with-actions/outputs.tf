output "budget" {
  description = "The cost budget with the budget action."
  value       = module.budget
}

output "policy" {
  description = "The IAM policy which the budget action attaches."
  value       = module.policy
}

output "group" {
  description = "The IAM group which the budget action attaches the policy to."
  value       = module.group
}
