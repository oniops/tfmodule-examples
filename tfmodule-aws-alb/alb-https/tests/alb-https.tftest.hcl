# Mock AWS provider: no credentials or network access are required.
# Data sources return fixed placeholder values instead of querying a real AWS account.
mock_provider "aws" {
  mock_data "aws_vpc" {
    defaults = {
      id         = "vpc-00000000000000001"
      cidr_block = "10.0.0.0/16"
    }
  }

  mock_data "aws_subnets" {
    defaults = {
      ids = ["subnet-00000000000000001", "subnet-00000000000000002"]
    }
  }

  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "000000000000"
    }
  }

  mock_data "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:ap-northeast-2:000000000000:certificate/00000000-0000-0000-0000-000000000000"
    }
  }
}

run "alb_https_listeners" {
  command = plan

  assert {
    condition     = module.alb.lb_name == "${module.ctx.name_prefix}-pub-alb"
    error_message = "Load Balancer name must follow {name_prefix}-{name}-alb."
  }

  assert {
    condition     = length(module.alb.http_tcp_listener_arns) == 1
    error_message = "HTTPS example must create 1 HTTP listener (80 redirect to 443)."
  }

  assert {
    condition     = length(module.alb.https_listener_arns) == 1
    error_message = "HTTPS example must create 1 HTTPS listener (443 fixed-response)."
  }
}
