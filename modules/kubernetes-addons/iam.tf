# ==============================================================================
# 🔐 SECURITY PARADIGM: IAM ROLES FOR SERVICE ACCOUNTS (IRSA)
# ==============================================================================
# We NEVER give AWS credentials to the EC2 nodes themselves. Instead, we use IRSA
# to grant AWS permissions directly to a specific Kubernetes Namespace and Pod.
# If a hacker breaches the frontend pod, they cannot read the S3 bucket because 
# only the backend pod's ServiceAccount is cryptographically mapped to this AWS Role.
# ==============================================================================

# 1. הגדרת הפוליסה: מה מותר לעשות (גישה מלאה רק לבאקט של הסביבה הנוכחית)
resource "aws_iam_policy" "backend_s3_policy" {
  count       = var.environment == "multi-tenant" ? 0 : 1
  name        = "devops-dogops-backend-s3-policy-${var.environment}"
  description = "Allow backend to access its specific S3 bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Effect = "Allow"
        Resource = [
          var.app_images_bucket_arn,
          "${var.app_images_bucket_arn}/*"
        ]
      }
    ]
  })
}

# 2. יצירת ה-Role שמחבר בין ה-Service Account בקוברנטיס לבין הפוליסה באמזון
module "backend_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.0"

  create_role = var.environment == "multi-tenant" ? false : true
  role_name   = "devops-dogops-backend-s3-role-${var.environment}"

  # כאן אנחנו אומרים: "רק הפודים שרצים תחת השם הזה מורשים להשתמש בתפקיד"
  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["${var.environment}:devops-dogops-backend"]
    }
  }

  role_policy_arns = {
    s3 = var.environment == "multi-tenant" ? "" : aws_iam_policy.backend_s3_policy[0].arn
  }
}


# 4. הרשאות עבור ExternalDNS לעדכן רשומות ב-Route 53
resource "aws_iam_policy" "external_dns" {
  name        = "devops-dogops-external-dns-${var.environment}"
  description = "Allow ExternalDNS to update Route53"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:ChangeResourceRecordSets"]
        Resource = ["arn:aws:route53:::hostedzone/*"]
      },
      {
        Effect = "Allow"
        Action = [
          "route53:ListHostedZones",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResource"
        ]
        Resource = ["*"]
      }
    ]
  })
}

module "external_dns_irsa_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "~> 5.0"

  role_name = "devops-dogops-external-dns-${var.environment}"

  oidc_providers = {
    main = {
      provider_arn = var.oidc_provider_arn
      # ה-ExternalDNS יותקן ב-Namespace שנקרא kube-system
      namespace_service_accounts = ["kube-system:external-dns"]
    }
  }

  role_policy_arns = {
    route53 = aws_iam_policy.external_dns.arn
  }
}
# ==============================================================================
# EXTERNAL SECRETS OPERATOR IRSA
# ==============================================================================
resource "aws_iam_policy" "external_secrets" {
  name        = "devops-dogops-external-secrets-${var.environment}"
  description = "Allow ESO to read secrets from AWS Secrets Manager"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetResourcePolicy", "secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret", "secretsmanager:ListSecretVersionIds"]
        Resource = ["arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:devops-dogops/*", "arn:aws:secretsmanager:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:secret:dogops/*"]
      }
    ]
  })
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

module "external_secrets_irsa_role" {
  source    = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version   = "~> 5.0"
  role_name = "devops-dogops-external-secrets-${var.environment}"
  oidc_providers = {
    main = {
      provider_arn               = var.oidc_provider_arn
      namespace_service_accounts = ["external-secrets:external-secrets"]
    }
  }
  role_policy_arns = {
    secrets = aws_iam_policy.external_secrets.arn
  }
}
