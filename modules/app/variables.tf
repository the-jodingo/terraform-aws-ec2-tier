variable "name" {
  description = "Name prefix for every resource"
  type        = string
}

variable "region" {
  description = "AWS region (passed to the app for the Secrets Manager client)"
  type        = string
}

variable "app_subnet_ids" {
  description = "Private subnets for the instances"
  type        = list(string)
}

variable "app_security_group_id" {
  description = "Security group for the instances"
  type        = string
}

variable "target_group_arn" {
  description = "Load balancer target group to register with"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "min_size" {
  description = "Minimum number of instances"
  type        = number
}

variable "max_size" {
  description = "Maximum number of instances"
  type        = number
}

variable "desired_capacity" {
  description = "Starting number of instances"
  type        = number
}

variable "cpu_target_percent" {
  description = "Average CPU the scaling policy aims for"
  type        = number
}

variable "db_host" {
  description = "Database host name"
  type        = string
}

variable "db_name" {
  description = "Database name"
  type        = string
}

variable "db_secret_arn" {
  description = "Secrets Manager secret with the database user name and password"
  type        = string
}
