terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Uncomment to use S3 backend (after creating the bucket manually)
  # backend "s3" {
  #   bucket = "your-terraform-state-bucket"
  #   key    = "three-tier-app/terraform.tfstate"
  #   region = "us-east-1"
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "three-tier-app"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# ─── VPC ─────────────────────────────────────────────────────────────────────
module "vpc" {
  source = "./modules/vpc"

  project_name = var.project_name
  environment  = var.environment
  vpc_cidr     = var.vpc_cidr
}

# ─── Security Groups ──────────────────────────────────────────────────────────
module "security_groups" {
  source = "./modules/security_groups"

  project_name = var.project_name
  environment  = var.environment
  vpc_id       = module.vpc.vpc_id
  your_ip      = var.your_ip
}

# ─── IAM ─────────────────────────────────────────────────────────────────────
module "iam" {
  source = "./modules/iam"

  project_name = var.project_name
  environment  = var.environment
  s3_bucket_arn = module.s3.bucket_arn
}

# ─── S3 ──────────────────────────────────────────────────────────────────────
module "s3" {
  source = "./modules/s3"

  project_name = var.project_name
  environment  = var.environment
}

# ─── EC2 ─────────────────────────────────────────────────────────────────────
module "ec2" {
  source = "./modules/ec2"

  project_name        = var.project_name
  environment         = var.environment
  public_subnet_ids   = module.vpc.public_subnet_ids
  private_subnet_ids  = module.vpc.private_subnet_ids
  alb_sg_id           = module.security_groups.alb_sg_id
  frontend_sg_id      = module.security_groups.frontend_sg_id
  backend_sg_id       = module.security_groups.backend_sg_id
  ec2_instance_profile = module.iam.ec2_instance_profile_name
  key_name            = var.key_name
  frontend_ami        = var.frontend_ami
  backend_ami         = var.backend_ami
  instance_type       = var.instance_type
  vpc_id              = module.vpc.vpc_id
  backend_url         = "http://${module.ec2.backend_private_ip}:5000"
  s3_bucket_name      = module.s3.bucket_name
}

# ─── RDS ─────────────────────────────────────────────────────────────────────
module "rds" {
  source = "./modules/rds"

  project_name   = var.project_name
  environment    = var.environment
  db_subnet_ids  = module.vpc.private_subnet_ids
  rds_sg_id      = module.security_groups.rds_sg_id
  db_name        = var.db_name
  db_username    = var.db_username
  db_password    = var.db_password
}
