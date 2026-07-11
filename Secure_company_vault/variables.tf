variable "aws_region" {
  description = "The AWS region to deploy resources in."
  type        = string
  default     = "us-east-1"
}

variable "bucket_prefix" {
    description = "Prefix for the S3 bucket name."
    type        = string
    default     = "secure-company-vault"
}

variable "hr_prefix" {
    type        = string
    default     = "hr-department"
}

variable "eng_prefix" {
    type        = string
    default     = "engineering-department"
}