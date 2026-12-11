output "dns_name" {
  description = "DNS name of the load balancer"
  value       = aws_lb.this.dns_name
}

output "target_group_arn" {
  description = "Target group the app instances register with"
  value       = aws_lb_target_group.app.arn
}
