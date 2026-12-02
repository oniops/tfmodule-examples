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
}

run "simple_alb" {
  command = plan

  assert {
    condition     = module.alb.lb_name == "${module.ctx.name_prefix}-pub-alb"
    error_message = "Load Balancer name must follow {name_prefix}-{name}-alb."
  }

  assert {
    condition     = output.pub_subnet_ids == toset(["subnet-00000000000000001", "subnet-00000000000000002"])
    error_message = "Public subnets must be resolved from the mocked aws_subnets data source."
  }

  assert {
    condition     = length(module.alb.http_tcp_listener_arns) == 0 && length(module.alb.https_listener_arns) == 0
    error_message = "Simple example must not create any listener."
  }
}
