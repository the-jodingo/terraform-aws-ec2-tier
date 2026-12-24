# Applies to a mocked AWS provider: no credentials, no cost.
mock_provider "aws" {}

variables {
  name   = "test"
  vpc_id = "vpc-12345678"
}

# apply, not plan: the security group ids that the rules point to exist only after an apply.
run "each_tier_accepts_only_the_tier_in_front" {
  assert {
    condition     = aws_vpc_security_group_ingress_rule.app_from_alb.referenced_security_group_id == aws_security_group.alb.id && aws_vpc_security_group_ingress_rule.app_from_alb.cidr_ipv4 == null
    error_message = "The app tier must accept traffic from the load balancer only."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.db_from_app.referenced_security_group_id == aws_security_group.app.id && aws_vpc_security_group_ingress_rule.db_from_app.cidr_ipv4 == null
    error_message = "The database must accept traffic from the app tier only."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.db_from_app.from_port == 3306 && aws_vpc_security_group_ingress_rule.db_from_app.to_port == 3306
    error_message = "The database must open port 3306 and nothing else."
  }

  assert {
    condition     = length(distinct([aws_security_group.alb.id, aws_security_group.app.id, aws_security_group.db.id])) == 3
    error_message = "Every tier needs its own security group."
  }
}
