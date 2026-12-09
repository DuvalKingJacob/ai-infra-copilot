variable "aws_account_id" {
  type = string
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.aws_account_id]
}

# Provider 6.75.0 exposes region only; no name/tag filter is supported.
# Results are candidates, not authorization to import. Stop on truncation.
list "aws_s3_bucket" "candidate" {
  provider         = aws
  limit            = 20
  include_resource = true
  config {
    region = var.aws_region
  }
}
