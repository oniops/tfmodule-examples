module "ctx" {
  source = "git::https://github.com/oniops/tfmodule-context.git?ref=v1.3.6"
  context = {
    project     = "ngrinder"
    region      = "ap-northeast-2"
    environment = "Testbed"
    customer    = "flytotheskey"
    department  = "DevOps"
    owner       = "master.ops@example.com"
    domain      = "example.com"
    pri_domain  = "exam.internal"
  }
  team        = "DevOps"
  cost_center = "20211129"
}

module "alb" {
  source = "git::https://github.com/oniops/tfmodule-aws-alb.git?ref=v1.3.0"

  context            = module.ctx.context
  name               = "pub"
  load_balancer_type = "application"

  vpc_id          = data.aws_vpc.this.id
  subnets         = toset(data.aws_subnets.pub.ids)
  security_groups = [aws_security_group.this.id]

  depends_on = [module.ctx]
}
