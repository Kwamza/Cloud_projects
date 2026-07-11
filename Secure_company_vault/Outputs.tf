output "bucket_name" {
  value = aws_s3_bucket.vault.id
}

output "hr_user_access_key_id" {
  value = aws_iam_access_key.hr_user.id
}

output "hr_user_secret_access_key" {
  value     = aws_iam_access_key.hr_user.secret
  sensitive = true
}

output "eng_user_access_key_id" {
  value = aws_iam_access_key.eng_user.id
}

output "eng_user_secret_access_key" {
  value     = aws_iam_access_key.eng_user.secret
  sensitive = true
}