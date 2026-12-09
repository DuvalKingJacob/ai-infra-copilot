policytest {
  targets = ["required-tags.policy.hcl"]
}

resource "aws_s3_bucket" "compliant_create" {
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = "platform", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "compliant_update" {
  meta = {
    operation = "update"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = "platform", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "compliant_no_op" {
  meta = {
    operation = "no-op"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = "platform", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "missing_tags" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
  }
}

resource "aws_s3_bucket" "empty_tags" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = {}
  }
}

resource "aws_s3_bucket" "null_tags" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = null
  }
}

resource "aws_s3_bucket" "missing_owner" {
  expect_failure = true
  meta = {
    operation = "update"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "missing_environment" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Owner = "platform", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "blank_environment" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "  ", Owner = "platform", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "null_owner" {
  expect_failure = true
  meta = {
    operation = "create"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = null, ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "blank_owner" {
  expect_failure = true
  meta = {
    operation = "update"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = "", ManagedBy = "Terraform" }
  }
}

resource "aws_s3_bucket" "wrong_manager" {
  expect_failure = true
  meta = {
    operation = "update"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Environment = "demo", Owner = "platform", ManagedBy = "manual" }
  }
}

resource "aws_s3_bucket" "unmanaged_no_op" {
  expect_failure = true
  meta = {
    operation = "no-op"
  }
  attrs = {
    bucket = "iac-adoption-fixture"
    tags = { Demo = "infrastructure-adoption" }
  }
}
