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

output "carts_table_name" {
  value = aws_dynamodb_table.carts.name
}

output "orders_db_endpoint" {
  value = aws_db_instance.orders.endpoint
}

output "orders_db_secret_arn" {
  description = "Secrets Manager ARN holding the master password"
  value       = aws_db_instance.orders.master_user_secret[0].secret_arn
}