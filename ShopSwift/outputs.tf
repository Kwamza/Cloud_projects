output "media_bucket_name" {
  value = aws_s3_bucket.media.bucket
}

output "media_bucket_arn" {
  value = aws_s3_bucket.media.arn
}

output "app_instance_id" {
  value = aws_instance.app.id
}

output "app_availability_zone" {
  value = aws_instance.app.availability_zone
}