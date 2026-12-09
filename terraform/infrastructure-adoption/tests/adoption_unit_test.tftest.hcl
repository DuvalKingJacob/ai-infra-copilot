mock_provider "aws" {}

variables {
  aws_account_id  = "123456789012"
  bucket_name     = "iac-adoption-123456789012-unit"
  demo_id         = "unit"
  import_existing = false
}

run "compliant_adoption_tags" {
  command = plan
  assert {
    condition     = aws_s3_bucket.adopted.tags.Environment == "demo" && aws_s3_bucket.adopted.tags.Owner == "platform-demo" && aws_s3_bucket.adopted.tags.ManagedBy == "Terraform"
    error_message = "Compliant mode must declare the required ownership tags."
  }
  assert {
    condition     = aws_s3_bucket.adopted.force_destroy == false
    error_message = "The demo must never empty buckets during deletion."
  }
}

run "noncompliant_baseline" {
  command = plan
  variables {
    compliant_tags = false
  }
  assert {
    condition     = !contains(keys(aws_s3_bucket.adopted.tags), "Environment") && !contains(keys(aws_s3_bucket.adopted.tags), "Owner") && aws_s3_bucket.adopted.tags.ManagedBy == "manual"
    error_message = "The baseline must preserve the deliberate tagging gap."
  }
}

run "reject_application_bucket" {
  command = plan
  variables {
    bucket_name = "sterling-property-assets-unmanaged"
  }
  expect_failures = [var.bucket_name]
}

run "reject_wrong_account_format" {
  command = plan
  variables {
    aws_account_id = "123"
  }
  expect_failures = [var.aws_account_id]
}

run "reject_blank_owner" {
  command = plan
  variables {
    owner = "  "
  }
  expect_failures = [var.owner]
}

run "reject_bad_demo_id" {
  command = plan
  variables {
    demo_id = "../production"
  }
  expect_failures = [var.demo_id]
}
