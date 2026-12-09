policy {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

resource_policy "aws_s3_bucket" "required_adoption_tags" {
  enforcement_level = "mandatory"
  operations        = ["create", "update", "no-op"]

  enforce {
    condition     = core::try(core::trimspace(attrs.tags.Environment) != "", false)
    error_message = "Set a nonblank Environment tag on the adopted bucket."
  }
  enforce {
    condition     = core::try(core::trimspace(attrs.tags.Owner) != "", false)
    error_message = "Set a nonblank Owner tag on the adopted bucket."
  }
  enforce {
    condition     = core::try(attrs.tags.ManagedBy == "Terraform", false)
    error_message = "Set ManagedBy = Terraform on the adopted bucket."
  }
}
