output "alb_dns_name" {
  description = "Public DNS of the Application Load Balancer"
  value       = module.ec2.alb_dns_name
}

output "frontend_public_ip" {
  description = "Public IP of frontend EC2"
  value       = module.ec2.frontend_public_ip
}

output "backend_private_ip" {
  description = "Private IP of backend EC2"
  value       = module.ec2.backend_private_ip
}

output "rds_endpoint" {
  description = "RDS PostgreSQL connection endpoint"
  value       = module.rds.rds_endpoint
}

output "s3_bucket_name" {
  description = "Name of the S3 static assets bucket"
  value       = module.s3.bucket_name
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}
