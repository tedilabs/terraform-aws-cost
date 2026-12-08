output "monitor" {
  description = "The ARN of the cost monitor."
  value       = aws_ce_anomaly_monitor.this.arn
}

output "alert_subscription" {
  description = "The alert subscription for the daily summary by email."
  value       = module.alert_subscription
}
