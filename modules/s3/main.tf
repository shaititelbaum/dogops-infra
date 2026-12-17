# modules/infrastructure/s3.tf

resource "aws_s3_bucket" "app_images" {
  bucket = "devops-dogops-images-${var.environment}"

  # הגדרה שמאפשרת לטראפורם למחוק את הבאקט גם אם יש בו קבצים (מושלם לפרויקטי סיום וטסטים)
  force_destroy = true

  tags = {
    Environment = var.environment
    Project     = "devops-dogops"
  }
}

# 1. הגדרת בעלות (Ownership) שנדרשת היום ב-AWS
resource "aws_s3_bucket_ownership_controls" "app_images" {
  bucket = aws_s3_bucket.app_images.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

# 2. פתיחת הגישה הציבורית (כדי שהמשתמשים יוכלו לראות את התמונות בדפדפן)
resource "aws_s3_bucket_public_access_block" "app_images" {
  bucket = aws_s3_bucket.app_images.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# 3. הגדרת ACL כציבורי לקריאה
resource "aws_s3_bucket_acl" "app_images" {
  depends_on = [
    aws_s3_bucket_ownership_controls.app_images,
    aws_s3_bucket_public_access_block.app_images,
  ]

  bucket = aws_s3_bucket.app_images.id
  acl    = "public-read"
}
# 4. פוליסת גישה שמבטיחה שכל הקבצים קריאים לכולם
resource "aws_s3_bucket_policy" "public_read" {
  bucket = aws_s3_bucket.app_images.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.app_images.arn}/*"
      }
    ]
  })
  depends_on = [aws_s3_bucket_public_access_block.app_images]
}

# 5. הגדרות CORS שמאפשרות לדפדפן להעלות ולקרוא תמונות
resource "aws_s3_bucket_cors_configuration" "app_images" {
  bucket = aws_s3_bucket.app_images.id

  cors_rule {
    allowed_headers = ["*"]
    allowed_methods = ["PUT", "POST", "GET", "HEAD"]
    allowed_origins = ["*"]
    expose_headers  = ["ETag"]
    max_age_seconds = 3000
  }
}
