resource "random_id" "suffix" {
    byte_length = 4
}

resource "aws_s3_bucket" "media" {
    bucket = "shopswift-media-${random_id.suffix.hex}"

    tags = {
        Project = "ShopSwift"
        Tier    = "storage"
        Purpose = "product-images-and-media"
    }
}

#Keep version history of objects
resource "aws_s3_bucket_versioning" "media" {
    bucket = aws_s3_bucket.media.id
    versioning_configuration {
        status = "Enabled"
    }
}

#Secure the bucket by blocking public access
#Real-world media is served via CloudFront, so public access is not needed
resource "aws_s3_bucket_public_access_block" "media" {
    bucket = aws_s3_bucket.media.id

    block_public_acls       = true
    block_public_policy     = true
    ignore_public_acls      = true
    restrict_public_buckets = true
}

#Lifecycle: tier old images to cheaper storage automatically
resource "aws_s3_bucket_lifecycle_configuration" "media" {
    bucket = aws_s3_bucket.media.id

    rule {
        id     = "archive-old-media"
        status = "Enabled"

        filter {
            prefix = "products/"
        }

        transition {
            days          = 30
            storage_class = "STANDARD_IA" #Infrequent Access
        }

        transition {
            days          = 90
            storage_class = "GLACIER" # deep Archive
        }
    }
}