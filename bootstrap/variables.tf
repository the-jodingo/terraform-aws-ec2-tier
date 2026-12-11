variable "aws_region" {
  description = "Region for the state bucket (use the same region as the main stack)"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix for the bucket name; the account ID is added to make it unique"
  type        = string
  default     = "three-tier"
}
