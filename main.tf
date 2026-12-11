locals {
  name = "${var.project_name}-${var.environment}"

  common_tags = merge(var.tags, {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
    Repository  = "github.com/the-jodingo/terraform-aws-ec2-tier"
  })
}

data "aws_caller_identity" "current" {}

# --- Tier 0: network -------------------------------------------------------

module "network" {
  source = "./modules/network"

  name                    = local.name
  vpc_cidr                = var.vpc_cidr
  az_count                = var.az_count
  single_nat_gateway      = var.single_nat_gateway
  flow_log_retention_days = var.log_retention_days
}

module "security" {
  source = "./modules/security"

  name   = local.name
  vpc_id = module.network.vpc_id
}

# --- Tier 1: web (load balancer) -------------------------------------------

module "alb" {
  source = "./modules/alb"

  name                  = local.name
  vpc_id                = module.network.vpc_id
  public_subnet_ids     = module.network.public_subnet_ids
  alb_security_group_id = module.security.alb_security_group_id
  certificate_arn       = var.certificate_arn
  deletion_protection   = var.alb_deletion_protection

  # Referencing the bucket policy (not the bucket) makes the ALB wait until
  # the policy that lets it write logs exists.
  access_logs_bucket = aws_s3_bucket_policy.logs.bucket
}

# --- Tier 2: app (Auto Scaling group) --------------------------------------

module "app" {
  source = "./modules/app"

  name                  = local.name
  region                = var.aws_region
  app_subnet_ids        = module.network.app_subnet_ids
  app_security_group_id = module.security.app_security_group_id
  target_group_arn      = module.alb.target_group_arn
  instance_type         = var.instance_type
  min_size              = var.asg_min_size
  max_size              = var.asg_max_size
  desired_capacity      = var.asg_desired_capacity
  cpu_target_percent    = var.cpu_target_percent
  db_host               = module.database.address
  db_name               = var.db_name
  db_secret_arn         = module.database.master_user_secret_arn
}

# --- Tier 3: data (RDS MySQL) ----------------------------------------------

module "database" {
  source = "./modules/database"

  name                 = local.name
  db_subnet_ids        = module.network.db_subnet_ids
  db_security_group_id = module.security.db_security_group_id
  engine_version       = var.db_engine_version
  instance_class       = var.db_instance_class
  allocated_storage    = var.db_allocated_storage
  db_name              = var.db_name
  username             = var.db_username
  multi_az             = var.db_multi_az
  deletion_protection  = var.db_deletion_protection
  skip_final_snapshot  = var.db_skip_final_snapshot
}
