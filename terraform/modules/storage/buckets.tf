variable "bucket_prefix" {
  description = "Prefix used for created buckets"
  type        = string
}

resource "aws_s3_bucket" "artifacts" {
  bucket = "${var.bucket_prefix}-artifacts"

  tags = {
    Purpose = "build-artifacts"
  }
}

output "artifacts_bucket_id" {
  value = aws_s3_bucket.artifacts.id
}
