output "address" {
  description = "Database host name"
  value       = aws_db_instance.this.address
}

output "endpoint" {
  description = "Database host name and port"
  value       = aws_db_instance.this.endpoint
}

output "master_user_secret_arn" {
  description = "Secrets Manager secret that RDS manages for the master user"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}
