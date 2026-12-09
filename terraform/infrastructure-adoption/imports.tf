# Declarative import is reviewed in the plan and executed only by an approved apply.
import {
  for_each = var.import_existing ? { demo = var.bucket_name } : {}
  to       = aws_s3_bucket.adopted
  id       = each.value
}
