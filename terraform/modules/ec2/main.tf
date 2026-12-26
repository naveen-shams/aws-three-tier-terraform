data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  ami_id = var.ami_id != "" ? var.ami_id : nonsensitive(data.aws_ssm_parameter.al2023.value)
}

resource "aws_lb" "main" {
  name               = "${var.project_name}-alb-${var.environment}"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_sg_id]
  subnets            = var.public_subnet_ids

  tags = { Name = "${var.project_name}-alb" }
}

resource "aws_lb_target_group" "frontend" {
  name     = "${var.project_name}-frontend-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    path                = "/health"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.frontend.arn
  }
}

resource "aws_lb_target_group_attachment" "frontend" {
  target_group_arn = aws_lb_target_group.frontend.arn
  target_id        = aws_instance.frontend.id
  port             = 80
}

resource "aws_instance" "frontend" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.public_subnet_ids[0]
  vpc_security_group_ids = [var.frontend_sg_id]
  key_name               = var.key_name
  iam_instance_profile   = var.ec2_instance_profile

  user_data = templatefile("${path.module}/templates/frontend_userdata.sh", {
    backend_url    = var.backend_url
    s3_bucket_name = var.s3_bucket_name
  })

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  # A newer AMI must not replace a running server.
  lifecycle { ignore_changes = [ami] }

  tags = { Name = "${var.project_name}-frontend-${var.environment}" }
}

resource "aws_instance" "backend" {
  ami                    = local.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.private_subnet_ids[0]
  vpc_security_group_ids = [var.backend_sg_id]
  key_name               = var.key_name
  iam_instance_profile   = var.ec2_instance_profile

  user_data = templatefile("${path.module}/templates/backend_userdata.sh", {
    aws_region    = var.aws_region
    db_host       = var.db_host
    db_name       = var.db_name
    db_secret_arn = var.db_secret_arn
  })

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  lifecycle { ignore_changes = [ami] }

  tags = { Name = "${var.project_name}-backend-${var.environment}" }
}
