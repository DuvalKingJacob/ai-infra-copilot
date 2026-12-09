variable "aws_account_id" {
  description = "Approved disposable AWS account; provider rejects any other account."
  type        = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "Supply the approved 12-digit AWS account ID."
  }
}

variable "aws_region" {
  description = "Region containing the disposable bucket."
  type        = string
  default     = "us-east-1"
}

variable "bucket_name" {
  description = "Exact existing empty disposable bucket; never an application bucket."
  type        = string
  validation {
    condition     = can(regex("^iac-adoption-[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$", var.bucket_name))
    error_message = "Use an iac-adoption- prefixed lowercase disposable bucket name (up to 63 characters)."
  }
}

variable "compliant_tags" {
  description = "True adds required tags; false reproduces the deliberately noncompliant baseline."
  type        = bool
  default     = true
}

variable "demo_id" {
  description = "Unique rehearsal ID, shared with setup tags."
  type        = string
  validation {
    condition     = can(regex("^[a-z0-9-]{3,32}$", var.demo_id))
    error_message = "Use 3-32 lowercase letters, digits or hyphens."
  }
}

variable "import_existing" {
  description = "Keep true for adoption. False is only for mocked unit tests or approved teardown after import."
  type        = bool
  default     = true
}

variable "owner" {
  description = "Team responsible for this disposable demo."
  type        = string
  default     = "platform-demo"
  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "Owner cannot be blank."
  }
}
