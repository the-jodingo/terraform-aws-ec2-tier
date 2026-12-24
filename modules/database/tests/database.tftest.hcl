# Plans against a mocked AWS provider: no credentials, no cost.
mock_provider "aws" {}

variables {
  name                 = "test"
  db_subnet_ids        = ["subnet-1", "subnet-2"]
  db_security_group_id = "sg-12345678"
  engine_version       = "8.4"
  instance_class       = "db.t4g.micro"
  allocated_storage    = 20
  db_name              = "appdb"
  username             = "appadmin"
  multi_az             = false
  deletion_protection  = false
  skip_final_snapshot  = true
}

run "private_encrypted_and_tls_only" {
  command = plan

  assert {
    condition     = aws_db_instance.this.storage_encrypted && !aws_db_instance.this.publicly_accessible
    error_message = "The database must be encrypted and private."
  }

  assert {
    condition     = aws_db_instance.this.manage_master_user_password && aws_db_instance.this.password == null
    error_message = "RDS must generate the password, so it never reaches the Terraform state."
  }

  assert {
    condition     = anytrue([for p in aws_db_parameter_group.this.parameter : p.name == "require_secure_transport" && p.value == "1"])
    error_message = "The database must refuse connections without TLS."
  }
}

run "production_settings_keep_a_final_snapshot" {
  command = plan

  variables {
    skip_final_snapshot = false
  }

  assert {
    condition     = aws_db_instance.this.final_snapshot_identifier == "test-mysql-final"
    error_message = "A final snapshot needs a name, or destroy fails."
  }
}
