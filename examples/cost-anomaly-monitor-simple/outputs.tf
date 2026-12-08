output "aws_services_monitor" {
  description = "The AWS managed cost anomaly monitor for AWS services."
  value       = module.aws_services_monitor
}

output "team_monitor" {
  description = "The customer managed cost anomaly monitor for the cost allocation tag values."
  value       = module.team_monitor
}
