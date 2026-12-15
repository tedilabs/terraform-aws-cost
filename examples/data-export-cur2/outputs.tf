output "data_export" {
  description = "The data export of CUR 2.0 (Cost and Usage Report 2.0)."
  value       = module.data_export
}

output "bucket" {
  description = "The bucket for the data export."
  value       = module.bucket
}
