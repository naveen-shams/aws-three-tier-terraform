# ─── Application Load Balancer ───────────────────────────────────────────────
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

# ─── Frontend EC2 (public subnet, serves React app via Nginx) ─────────────────
resource "aws_instance" "frontend" {
  ami                    = var.frontend_ami
  instance_type          = var.instance_type
  subnet_id              = var.public_subnet_ids[0]
  vpc_security_group_ids = [var.frontend_sg_id]
  key_name               = var.key_name
  iam_instance_profile   = var.ec2_instance_profile

  user_data = base64encode(templatefile("${path.module}/templates/frontend_userdata.sh", {
    backend_url    = var.backend_url
    s3_bucket_name = var.s3_bucket_name
  }))

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.project_name}-frontend-${var.environment}" }
}

# ─── Backend EC2 (private subnet, serves Flask API) ───────────────────────────
resource "aws_instance" "backend" {
  ami                    = var.backend_ami
  instance_type          = var.instance_type
  subnet_id              = var.private_subnet_ids[0]
  vpc_security_group_ids = [var.backend_sg_id]
  key_name               = var.key_name
  iam_instance_profile   = var.ec2_instance_profile

  user_data = base64encode(file("${path.module}/templates/backend_userdata.sh"))

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.project_name}-backend-${var.environment}" }
}
