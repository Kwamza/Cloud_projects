terraform {
  backend "s3" {
    bucket       = "my-webapp-tf-state-258083583252"
    key          = "project1/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}