# Plans against a mocked AWS provider: no credentials, no cost.
mock_provider "aws" {}

variables {
  name                  = "test"
  vpc_id                = "vpc-12345678"
  public_subnet_ids     = ["subnet-1", "subnet-2"]
  alb_security_group_id = "sg-12345678"
  access_logs_bucket    = "test-logs"
}

run "http_only_without_a_certificate" {
  command = plan

  assert {
    condition     = length(aws_lb_listener.https) == 0 && aws_lb_listener.http.default_action[0].type == "forward"
    error_message = "Without a certificate, port 80 must serve the app."
  }
}

run "a_certificate_redirects_http_to_https" {
  command = plan

  variables {
    certificate_arn = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-2222-3333-4444-555555555555"
  }

  assert {
    condition     = length(aws_lb_listener.https) == 1 && aws_lb_listener.http.default_action[0].type == "redirect"
    error_message = "With a certificate, port 80 must redirect to HTTPS."
  }

  assert {
    condition     = startswith(aws_lb_listener.https[0].ssl_policy, "ELBSecurityPolicy-TLS13")
    error_message = "HTTPS must use a TLS 1.3 policy."
  }
}
