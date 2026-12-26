# Three-tier web app on AWS with Terraform

[![Three-Tier App](https://github.com/naveen-shams/aws-three-tier-terraform/actions/workflows/deploy.yml/badge.svg)](https://github.com/naveen-shams/aws-three-tier-terraform/actions/workflows/deploy.yml)

A web page, a Flask API and a PostgreSQL database, each in its own layer of a private AWS network. Terraform creates all of it.

```mermaid
flowchart LR
    browser([Browser]) --> alb["Load balancer<br/>public, two zones"]
    alb --> web["Nginx<br/>public subnet"]
    web -- "/api" --> api["Flask API<br/>private subnet"]
    api --> db[("PostgreSQL<br/>private subnets")]
    secrets["Secrets Manager"] -. "password" .-> api
```

## What it shows

- **Each layer accepts app traffic only from the layer before it.** The security groups refer to each other, not to address ranges. SSH is open to one address that you choose.
- **No password in the code.** RDS makes the database password and keeps it in AWS Secrets Manager. The API server may read that one secret and nothing else there.
- **Encrypted storage** for the servers, the database and the S3 bucket.
- **Six small Terraform modules:** network, security groups, IAM, S3, servers and database.
- **Tests on every push.** The API is tested against a real PostgreSQL, and the Terraform code is validated.

## Try the API on your PC

You need Docker.

```bash
git clone https://github.com/naveen-shams/aws-three-tier-terraform.git
cd aws-three-tier-terraform
docker network create demo
docker run -d --name db --network demo -e POSTGRES_USER=appuser -e POSTGRES_DB=appdb -e POSTGRES_PASSWORD=demo postgres:15-alpine
docker build -t backend backend
docker run --rm --network demo -p 5000:5000 -e DB_HOST=db -e DB_PASSWORD=demo backend
```

Then open <http://localhost:5000/api/health>.

| Method | Path | |
|---|---|---|
| GET | `/api/health` | Is the API up, and does it reach the database? |
| GET | `/api/users` | List the users |
| POST | `/api/users` | Add a user: `{"name": "Ann", "email": "ann@example.com"}` |

## Deploy to AWS

**This costs money.** The NAT gateway and the load balancer are not in the free tier. Run `terraform destroy` when you are done.

You need [Terraform](https://developer.hashicorp.com/terraform/install) 1.5 or newer, the AWS CLI set up with `aws configure`, and an EC2 key pair.

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # fill in your address and key name
terraform init
terraform plan
terraform apply
aws s3 sync ../frontend/ "s3://$(terraform output -raw s3_bucket_name)/frontend/"
terraform output alb_dns_name
```

The web server copies the page from S3 when it first starts. If it started before the upload, it shows a placeholder. To replace that, run `terraform apply -replace=module.ec2.aws_instance.frontend`.

You can also deploy from GitHub: **Actions > Three-Tier App > Run workflow**. It never deploys by itself. It needs the secrets `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `YOUR_IP`, `KEY_NAME` and `TF_STATE_BUCKET`.

## Limits

- The checks validate the Terraform code. They do not create anything on AWS.
- One server per layer and one database, to keep the cost down. `multi_az` in the RDS module adds a standby database.
- HTTP only. HTTPS needs a domain name and a certificate.

## Licence

[MIT](LICENSE)
