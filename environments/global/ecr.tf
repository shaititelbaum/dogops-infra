# environments/global/main.tf

# ==============================================================================
# 1. הגדרת משאבי ה-ECR בטראפורם
# ==============================================================================

resource "aws_ecr_repository" "backend" {
  name                 = "devops-dogops-backend"
  image_tag_mutability = "MUTABLE"
}

resource "aws_ecr_repository" "frontend" {
  name                 = "devops-dogops-frontend"
  image_tag_mutability = "MUTABLE"
}

# ==============================================================================
# 2. בלוקי ה-Import לאימוץ המאגרים הקיימים ב-AWS
# ==============================================================================

import {
  to = aws_ecr_repository.backend
  id = "devops-dogops-backend"
}

import {
  to = aws_ecr_repository.frontend
  id = "devops-dogops-frontend"
}

# ==============================================================================
# 3. מדיניות מחזור חיים עבור מאגר הבקנד
# ==============================================================================

resource "aws_ecr_lifecycle_policy" "backend_policy" {
  repository = aws_ecr_repository.backend.name # 👈 חיבור דינמי למאגר הבקנד המיובא

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 5 test images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["test-"]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep last 5 staging images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["staging-"]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 3
        description  = "Keep last 10 production releases"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 4
        description  = "Clean untagged images older than 14 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 14
        }
        action = { type = "expire" }
      }
    ]
  })
}

# ==============================================================================
# 4. מדיניות מחזור חיים עבור מאגר הפרונטנד
# ==============================================================================

resource "aws_ecr_lifecycle_policy" "frontend_policy" {
  repository = aws_ecr_repository.frontend.name # 👈 חיבור דינמי למאגר הפרונטנד המיובא

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 5 test images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["test-"]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 2
        description  = "Keep last 5 staging images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["staging-"]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 3
        description  = "Keep last 10 production releases"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["v"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = { type = "expire" }
      },
      {
        rulePriority = 4
        description  = "Clean untagged images older than 14 days"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 14
        }
        action = { type = "expire" }
      }
    ]
  })
}