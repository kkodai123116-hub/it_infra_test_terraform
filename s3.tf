resource "aws_s3_bucket" "website" {
  bucket = "${var.project_name}-web"
}

resource "aws_s3_bucket_website_configuration" "website" {
  bucket = aws_s3_bucket.website.id

  index_document {
    suffix = "index.html"
  }
}

resource "aws_s3_bucket_public_access_block" "website" {
  bucket = aws_s3_bucket.website.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "website" {

  bucket = aws_s3_bucket.website.id

  depends_on = [
    aws_s3_bucket_public_access_block.website
  ]

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "PublicReadAppFilesOnly"
        Effect = "Allow"

        Principal = "*"

        Action = [
          "s3:GetObject"
        ]

        Resource = [
          "${aws_s3_bucket.website.arn}/index.html",
          "${aws_s3_bucket.website.arn}/exam.html",
          "${aws_s3_bucket.website.arn}/common.js",
          "${aws_s3_bucket.website.arn}/questions-meta.js",
          "${aws_s3_bucket.website.arn}/questions-content.js"
        ]
      }
    ]
  })
}

resource "aws_s3_bucket" "storage" {
  bucket = "${var.project_name}-storage"
}

resource "aws_s3_bucket_ownership_controls" "storage" {

  bucket = aws_s3_bucket.storage.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_cors_configuration" "storage" {

  bucket = aws_s3_bucket.storage.id

  cors_rule {

    allowed_headers = ["*"]

    allowed_methods = [
      "GET",
      "PUT",
      "HEAD"
    ]

    allowed_origins = [
      local.website_origin,
      "http://localhost"
    ]

    expose_headers = [
      "ETag"
    ]

    max_age_seconds = 3000
  }
}


