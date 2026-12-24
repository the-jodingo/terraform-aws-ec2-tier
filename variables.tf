# --- General ---------------------------------------------------------------

variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Short name used in every resource name"
  type        = string
  default     = "three-tier"
}

variable "environment" {
  description = "Environment name, for example dev or prod"
  type        = string
  default     = "dev"
}

variable "tags" {
  description = "Extra tags added to every resource"
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "Days to keep VPC flow logs"
  type        = number
  default     = 365
}

# --- Network ---------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "az_count" {
  description = "Number of Availability Zones to use (2 or 3)"
  type        = number
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "single_nat_gateway" {
  description = "Use one NAT gateway for all AZs (cheaper) instead of one per AZ (more resilient)"
  type        = bool
  default     = true
}

# --- Web / app tier --------------------------------------------------------

variable "instance_type" {
  description = "EC2 instance type for the app tier"
  type        = string
  default     = "t3.micro"
}

variable "asg_min_size" {
  description = "Minimum number of app instances"
  type        = number
  default     = 2
}

variable "asg_max_size" {
  description = "Maximum number of app instances"
  type        = number
  default     = 4

  validation {
    condition     = var.asg_min_size <= var.asg_max_size
    error_message = "asg_max_size must not be smaller than asg_min_size."
  }
}

variable "asg_desired_capacity" {
  description = "Number of app instances to start with"
  type        = number
  default     = 2

  validation {
    condition     = var.asg_desired_capacity >= var.asg_min_size && var.asg_desired_capacity <= var.asg_max_size
    error_message = "asg_desired_capacity must be between asg_min_size and asg_max_size."
  }
}

variable "cpu_target_percent" {
  description = "Average CPU the Auto Scaling group keeps the instances at"
  type        = number
  default     = 50
}

variable "certificate_arn" {
  description = "ACM certificate ARN for HTTPS. Leave empty to serve HTTP only."
  type        = string
  default     = ""
}

variable "alb_deletion_protection" {
  description = "Protect the load balancer from deletion (turn on for production)"
  type        = bool
  default     = false
}

variable "logs_force_destroy" {
  description = "Let terraform destroy delete the log bucket even when it holds logs (lab only)"
  type        = bool
  default     = true
}

# --- Database tier ---------------------------------------------------------

variable "db_engine_version" {
  description = "RDS for MySQL major version"
  type        = string
  default     = "8.4"
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_allocated_storage" {
  description = "Initial database storage in GiB"
  type        = number
  default     = 20
}

variable "db_name" {
  description = "Name of the database created on the instance"
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Master user name. RDS generates and stores the password in Secrets Manager."
  type        = string
  default     = "appadmin"
}

variable "db_multi_az" {
  description = "Run a standby database in a second AZ (turn on for production)"
  type        = bool
  default     = false
}

variable "db_deletion_protection" {
  description = "Protect the database from deletion (turn on for production)"
  type        = bool
  default     = false
}

variable "db_skip_final_snapshot" {
  description = "Skip the final snapshot on destroy (lab only; set false for production)"
  type        = bool
  default     = true
}
