resource "random_id" "suffix" {
    byte_length = 4
}

resource "aws_s3_bucket" "vault" {
    bucket = "${var.bucket_prefix}-${random_id.suffix.hex}" 
}

# Security baseline - lock the bucket down from the internet.
resource "aws_s3_bucket_public_access_block" "vault" {

  bucket                  = aws_s3_bucket.vault.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "vault" {
    bucket = aws_s3_bucket.vault.id
    versioning_configuration {
        status = "Enabled"
    }
}

# The "folders"
resource "aws_s3_object" "hr_folder" {
    bucket = aws_s3_bucket.vault.id
    key    = "${var.hr_prefix}/"
}

resource "aws_s3_object" "eng_folder" {
    bucket = aws_s3_bucket.vault.id
    key    = "${var.eng_prefix}/"
}