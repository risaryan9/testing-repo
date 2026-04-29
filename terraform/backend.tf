terraform {
  backend "s3" {
    bucket         = "acme-terraform-state"
    key            = "prod/infra.tfstate"
    region         = "us-east-1"
    dynamodb_table = "acme-terraform-locks"
    encrypt        = true
  }
}
