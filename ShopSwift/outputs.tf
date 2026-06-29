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

output "app_b_availability_zone" {
  value = aws_instance.app_b.availability_zone
}

output "efs_id" {
  value = aws_efs_file_system.shared.id
}

output "app_b_instance_id" {
  value = aws_instance.app_b.id
}