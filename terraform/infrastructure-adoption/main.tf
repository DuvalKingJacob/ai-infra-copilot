# No dependency on app-platform, shared state, modules, or application outputs.
resource "aws_s3_bucket" "adopted" {
  bucket        = var.bucket_name
  force_destroy = false
  tags          = local.tags

  lifecycle {
    prevent_destroy = true
  }
}
