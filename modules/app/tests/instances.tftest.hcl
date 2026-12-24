# Plans against a mocked AWS provider: no credentials, no cost.
mock_provider "aws" {
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }

  mock_data "aws_ssm_parameter" {
    defaults = {
      insecure_value = "ami-0123456789abcdef0"
    }
  }
}

variables {
  name                  = "test"
  region                = "us-east-1"
  app_subnet_ids        = ["subnet-1", "subnet-2"]
  app_security_group_id = "sg-12345678"
  target_group_arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/test/0123456789abcdef"
  instance_type         = "t3.micro"
  min_size              = 2
  max_size              = 4
  desired_capacity      = 2
  cpu_target_percent    = 50
  db_host               = "db.example.internal"
  db_name               = "appdb"
  db_secret_arn         = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test"
}

run "instances_are_locked_down" {
  command = plan

  assert {
    condition     = aws_launch_template.app.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required."
  }

  assert {
    condition     = tobool(aws_launch_template.app.block_device_mappings[0].ebs[0].encrypted)
    error_message = "The root volume must be encrypted."
  }

  assert {
    condition     = aws_autoscaling_group.app.health_check_type == "ELB"
    error_message = "The group must replace instances that fail the load balancer health check."
  }
}

run "boot_script_is_fully_rendered" {
  command = plan

  assert {
    condition     = strcontains(base64decode(aws_launch_template.app.user_data), "DB_SECRET_ARN=${var.db_secret_arn}")
    error_message = "The boot script did not receive the secret ARN."
  }
}

run "x86_instances_get_an_x86_image" {
  command = plan

  override_data {
    target = data.aws_ec2_instance_type.app
    values = { supported_architectures = ["x86_64"] }
  }

  assert {
    condition     = endswith(data.aws_ssm_parameter.al2023.name, "-x86_64")
    error_message = "An x86 instance type needs an x86 image."
  }
}

run "graviton_instances_get_an_arm_image" {
  command = plan

  variables {
    instance_type = "t4g.micro"
  }

  override_data {
    target = data.aws_ec2_instance_type.app
    values = { supported_architectures = ["arm64"] }
  }

  assert {
    condition     = endswith(data.aws_ssm_parameter.al2023.name, "-arm64")
    error_message = "A Graviton instance type needs an ARM image."
  }
}
