resource "aws_s3_bucket_lifecycle_configuration" "vault" {
  bucket = aws_s3_bucket.vault.id

  rule {
    id     = "engineering-logs-to-glacier"
    status = "Enabled"

    filter {
      prefix = "${var.eng_prefix}/"   # ONLY engineering files
    }

    transition {
      days          = 14
      storage_class = "GLACIER"       # = Glacier Flexible Retrieval
    }
  }

  # Because versioning is a separate resource, make the lifecycle wait for it
  # to avoid an eventual-consistency race on apply.
  depends_on = [aws_s3_bucket_versioning.vault]
}