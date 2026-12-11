output "app_url" {
  description = "Open this in a browser"
  value       = var.certificate_arn == "" ? "http://${module.alb.dns_name}" : "https://${module.alb.dns_name}"
}

output "alb_dns_name" {
  description = "DNS name of the load balancer"
  value       = module.alb.dns_name
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.network.vpc_id
}

output "public_subnet_ids" {
  description = "Public subnets (load balancer, NAT gateway)"
  value       = module.network.public_subnet_ids
}

output "app_subnet_ids" {
  description = "Private app subnets (EC2 instances)"
  value       = module.network.app_subnet_ids
}

output "db_subnet_ids" {
  description = "Private database subnets (no internet route)"
  value       = module.network.db_subnet_ids
}

output "asg_name" {
  description = "Name of the app Auto Scaling group"
  value       = module.app.asg_name
}

output "rds_endpoint" {
  description = "Database endpoint (reachable only from the app tier)"
  value       = module.database.endpoint
}

output "db_secret_arn" {
  description = "Secrets Manager secret that holds the generated database password"
  value       = module.database.master_user_secret_arn
}

output "logs_bucket" {
  description = "S3 bucket with the load balancer access logs"
  value       = aws_s3_bucket.logs.bucket
}
