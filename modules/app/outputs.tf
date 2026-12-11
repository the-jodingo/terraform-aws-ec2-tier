output "asg_name" {
  description = "Name of the Auto Scaling group"
  value       = aws_autoscaling_group.app.name
}

output "instance_role_name" {
  description = "IAM role attached to the app instances"
  value       = aws_iam_role.app.name
}
