# Three-Tier AWS Web Application with Terraform

A production-style three-tier web application deployed on AWS, fully provisioned with Terraform. Demonstrates real-world DevOps skills including Infrastructure as Code, cloud networking, security best practices, and CI/CD automation.

## Architecture

```
Internet
    │
    ▼
Application Load Balancer  (Public Subnet)
    │
    ├──► EC2 Frontend - Nginx  (Public Subnet)
    │
    └──► EC2 Backend - Flask   (Private Subnet)
              │
              ├──► RDS PostgreSQL  (DB Subnet, Encrypted)
              │
              └──► S3 Bucket  (Static Assets, Versioned)

All resources inside a custom VPC with IAM least-privilege roles
```

## Tech Stack

| Layer | Technology |
|---|---|
| Infrastructure | Terraform, AWS |
| Networking | VPC, Subnets, IGW, NAT Gateway, ALB, Security Groups |
| Compute | EC2 (t3.micro), IAM Instance Profiles |
| Backend | Python Flask, Gunicorn |
| Database | RDS PostgreSQL 15 (Encrypted, Multi-AZ ready) |
| Storage | S3 (Versioned, Server-side encrypted) |
| CI/CD | GitHub Actions |
| OS | Amazon Linux 2023 |

## Features

- **Custom VPC** with public, private, and DB subnets across 2 Availability Zones
- **Application Load Balancer** with health checks and HTTPS-ready listener
- **Security Groups** following least-privilege — each tier only talks to the tier above/below it
- **IAM Roles** — EC2 instances use instance profiles, no hardcoded credentials
- **RDS PostgreSQL** with encryption at rest, automated backups, and enhanced monitoring
- **S3 bucket** with versioning, encryption, and lifecycle rules
- **NAT Gateway** — backend EC2 has outbound internet but no inbound exposure
- **GitHub Actions** pipeline — runs tests → plans Terraform on PR → deploys on merge to main

## Project Structure

```
three-tier-aws-app/
├── terraform/
│   ├── main.tf              # Root module — wires all modules together
│   ├── variables.tf
│   ├── outputs.tf
│   └── modules/
│       ├── vpc/             # VPC, subnets, IGW, NAT GW, route tables
│       ├── security_groups/ # ALB, frontend, backend, RDS security groups
│       ├── iam/             # EC2 IAM role, S3 access policy, instance profile
│       ├── s3/              # Static assets bucket with versioning + encryption
│       ├── ec2/             # ALB, frontend EC2, backend EC2, user data scripts
│       └── rds/             # PostgreSQL RDS instance + monitoring role
├── backend/
│   ├── app.py               # Flask REST API (CRUD users from PostgreSQL)
│   ├── requirements.txt
│   └── Dockerfile
├── frontend/
│   └── index.html           # Web UI — shows system status + users from DB
└── .github/workflows/
    └── deploy.yml           # CI/CD — test → plan → deploy
```

## Prerequisites

- AWS account with Free Tier (EC2 t3.micro, RDS db.t3.micro are free tier eligible)
- [Terraform](https://developer.hashicorp.com/terraform/downloads) >= 1.5
- [AWS CLI](https://aws.amazon.com/cli/) configured (`aws configure`)
- An EC2 Key Pair created in AWS Console

## Deployment Steps

### 1. Clone the repo

```bash
git clone https://github.com/naveen-shams/three-tier-aws-app.git
cd three-tier-aws-app
```

### 2. Configure variables

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
nano terraform.tfvars
```

### 3. Get your public IP

```bash
curl ifconfig.me
# Paste this into terraform.tfvars as your_ip = "x.x.x.x/32"
```

### 4. Deploy with Terraform

```bash
terraform init      # Download providers
terraform validate  # Check for syntax errors
terraform plan      # Preview what will be created
terraform apply     # Create all AWS resources (~8 minutes)
```

### 5. Access the app

After apply completes:

```bash
terraform output alb_dns_name
# Open this URL in your browser
```

### 6. Destroy when done (to avoid charges)

```bash
terraform destroy
```

## CI/CD Pipeline

The GitHub Actions pipeline (`.github/workflows/deploy.yml`) runs automatically:

| Trigger | Action |
|---|---|
| Pull Request | Run backend tests → `terraform plan` (shows changes, no apply) |
| Push to `main` | Run backend tests → Upload frontend to S3 → `terraform apply` |

**GitHub Secrets required:**
- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `DB_PASSWORD`
- `YOUR_IP`
- `KEY_NAME`

## Security Highlights

- No hardcoded credentials anywhere in the codebase
- Backend EC2 is in a **private subnet** — not reachable from the internet directly
- RDS is in a **DB-only subnet** — only the backend security group can connect to port 5432
- All S3 data is encrypted with AES-256 at rest
- All EBS volumes are encrypted
- IAM follows **least-privilege** — EC2 only has S3 access to its own bucket
- SSH access restricted to your IP only via Security Group rule

## Screenshots

> Add screenshots of:
> 1. `terraform apply` output showing resources created
> 2. The web app loaded in browser (with users table populated)
> 3. AWS Console showing VPC, EC2, RDS resources
> 4. GitHub Actions pipeline passing

## Author

**Mohamed Naveen Shams** — DevOps Engineer  
[LinkedIn](https://linkedin.com/in/naveen-shams) · [GitHub](https://github.com/naveen-shams)
