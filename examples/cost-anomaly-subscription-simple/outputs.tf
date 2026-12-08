output "monitor" {
  description = "The ARN of the cost monitor."
  value       = aws_ce_anomaly_monitor.this.arn
}

output "daily_summary" {
  description = "The alert subscription for the daily summary by email."
  value       = module.daily_summary
}

output "immediate_alert" {
  description = "The alert subscription for the individual alerts by Amazon SNS."
  value       = module.immediate_alert
}

output "sns_topic" {
  description = "The ARN of the SNS topic for the individual alerts."
  value       = aws_sns_topic.this.arn
}
