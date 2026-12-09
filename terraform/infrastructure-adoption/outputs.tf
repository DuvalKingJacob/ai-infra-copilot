output "bucket_name" {
  description = "Exact bucket selected for adoption."
  value       = aws_s3_bucket.adopted.bucket
}

output "declared_tags" {
  description = "Planned tags, not evidence that AWS was updated."
  value       = aws_s3_bucket.adopted.tags
}
