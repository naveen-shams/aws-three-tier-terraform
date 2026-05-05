resource "aws_s3_bucket" "static_assets" {
  bucket        = "${var.project_name}-static-assets-${var.environment}-${random_id.suffix.hex}"
  force_destroy = true # Allow terraform destroy to empty the bucket

  tags = { Name = "${var.project_name}-static-assets" }
}

resource "random_id" "suffix" {
  byte_length = 4
}

# Block all public access (assets served via EC2/CloudFront, not directly)
resource "aws_s3_bucket_public_access_block" "static_assets" {
  bucket = aws_s3_bucket.static_assets.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Enable versioning for rollbacks
resource "aws_s3_bucket_versioning" "static_assets" {
  bucket = aws_s3_bucket.static_assets.id
  versioning_configuration { status = "Enabled" }
}

# Server-side encryption at rest
resource "aws_s3_bucket_server_side_encryption_configuration" "static_assets" {
  bucket = aws_s3_bucket.static_assets.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# Lifecycle: delete old versions after 30 days to save cost
resource "aws_s3_bucket_lifecycle_configuration" "static_assets" {
  bucket = aws_s3_bucket.static_assets.id

  rule {
    id     = "delete-old-versions"
    status = "Enabled"

    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}
