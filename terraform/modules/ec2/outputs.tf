output "alb_dns_name"        { value = aws_lb.main.dns_name }
output "frontend_public_ip"  { value = aws_instance.frontend.public_ip }
output "backend_private_ip"  { value = aws_instance.backend.private_ip }
