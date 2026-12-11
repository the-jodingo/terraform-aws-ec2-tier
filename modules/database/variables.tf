variable "name" {
  description = "Name prefix for every resource"
  type        = string
}

variable "db_subnet_ids" {
  description = "Private database subnets (one per AZ)"
  type        = list(string)
}

variable "db_security_group_id" {
  description = "Security group for the database"
  type        = string
}

variable "engine_version" {
  description = "RDS for MySQL major version, for example 8.4"
  type        = string
}

variable "instance_class" {
  description = "RDS instance class"
  type        = string
}

variable "allocated_storage" {
  description = "Initial storage in GiB"
  type        = number
}

variable "db_name" {
  description = "Database to create"
  type        = string
}

variable "username" {
  description = "Master user name"
  type        = string
}

variable "multi_az" {
  description = "Run a standby in a second AZ"
  type        = bool
}

variable "deletion_protection" {
  description = "Protect the instance from deletion"
  type        = bool
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on destroy"
  type        = bool
}
