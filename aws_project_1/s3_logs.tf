# ---- S3 Logs Bucket ----
resource "aws_s3_bucket" "app_logs" {
  bucket        = "my-webapp-logs-${data.aws_caller_identity.current.account_id}"
  force_destroy = true   # Allows terraform destroy to delete bucket even if it has logs

  tags = { Name = "my-webapp-logs" }
}

resource "aws_s3_bucket_versioning" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "app_logs" {
  bucket                  = aws_s3_bucket.app_logs.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

# Lifecycle rule — automatically delete logs older than 30 days
resource "aws_s3_bucket_lifecycle_configuration" "app_logs" {
  bucket = aws_s3_bucket.app_logs.id

  rule {
    id     = "expire-old-logs"
    status = "Enabled"

    filter {
      prefix = "logs/"
    }

    expiration {
      days = 30
    }
  }
}

# ---- IAM: allow EC2 instances to write logs to S3 ----
resource "aws_iam_policy" "s3_logs_write" {
  name        = "my-webapp-s3-logs-write"
  description = "Allow EC2 instances to write app logs to S3"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject"
        ]
        Resource = "${aws_s3_bucket.app_logs.arn}/logs/*"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "s3_logs_write" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = aws_iam_policy.s3_logs_write.arn
}

# ---- Data source to get account ID ----
data "aws_caller_identity" "current" {}