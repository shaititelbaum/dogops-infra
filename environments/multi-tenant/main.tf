module "vpc" {
  source = "../../modules/vpc"

  environment = "multi-tenant"
  vpc_cidr    = "10.2.0.0/16"
}

# ------------------------------------------------------------------------------
# MULTI-TENANT RESOURCES (Test, Staging, Prod)
# ------------------------------------------------------------------------------
locals {
  tenants = toset(["test", "staging", "prod"])
}

module "rds" {
  source   = "../../modules/rds"
  for_each = local.tenants

  environment       = each.key
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  vpc_cidr          = "10.2.0.0/16"
  postgres_password = local.db_creds.password
  postgres_username = local.db_creds.username
}

module "s3" {
  source   = "../../modules/s3"
  for_each = local.tenants

  environment = each.key
}

module "eks" {
  source = "../../modules/eks"

  environment        = "multi-tenant"
  vpc_id             = module.vpc.vpc_id
  private_subnets    = module.vpc.private_subnets
  node_instance_type = "t3.medium"
}

module "kubernetes_addons" {
  source = "../../modules/kubernetes-addons"

  environment     = "multi-tenant"
  vpc_cidr        = "10.2.0.0/16"
  vpc_id          = module.vpc.vpc_id
  private_subnets = module.vpc.private_subnets

  # For multi-tenant, we pass the staging DB/Bucket as placeholders to the addon module
  # because the addon module's single-tenant resources are turned off anyway.
  db_host               = module.rds["staging"].db_address
  app_images_bucket_arn = module.s3["staging"].bucket_arn

  oidc_provider_arn        = module.eks.oidc_provider_arn
  node_group_iam_role_name = module.eks.node_group_iam_role_name

  grafana_admin_password = var.grafana_admin_password
  postgres_password      = local.db_creds.password
  postgres_username      = local.db_creds.username
  domain_name            = "dogops.co"
}

# ------------------------------------------------------------------------------
# MULTI-TENANT IAM / IRSA
# ------------------------------------------------------------------------------
resource "aws_iam_policy" "backend_s3_policy" {
  for_each    = local.tenants
  name        = "devops-dogops-backend-s3-policy-${each.key}"
  description = "Allow backend to access its specific S3 bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:ListBucket"]
        Effect = "Allow"
        Resource = [
          module.s3[each.key].bucket_arn,
          "${module.s3[each.key].bucket_arn}/*"
        ]
      }
    ]
  })
}

module "backend_irsa_role" {
  source   = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version  = "~> 5.0"
  for_each = local.tenants

  role_name = "devops-dogops-backend-s3-role-${each.key}"

  oidc_providers = {
    main = {
      provider_arn               = module.eks.oidc_provider_arn
      namespace_service_accounts = ["${each.key}:devops-dogops-backend"]
    }
  }

  role_policy_arns = {
    s3 = aws_iam_policy.backend_s3_policy[each.key].arn
  }
}

# ------------------------------------------------------------------------------
# MULTI-TENANT SECRETS (Postgres)
# ------------------------------------------------------------------------------
data "aws_secretsmanager_secret_version" "postgres_master" {
  secret_id = "devops-dogops/global/postgres-master"
}

locals {
  db_creds = jsondecode(data.aws_secretsmanager_secret_version.postgres_master.secret_string)
}

resource "aws_secretsmanager_secret" "multi_db_secret" {
  for_each                = local.tenants
  name                    = "devops-dogops/multi-tenant/${each.key}/postgres"
  description             = "Database credentials for the ${each.key} environment"
  recovery_window_in_days = 0

  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Environment = each.key
    Project     = "devops-dogops"
  }
}

resource "aws_secretsmanager_secret_version" "multi_db_secret_val" {
  for_each  = local.tenants
  secret_id = aws_secretsmanager_secret.multi_db_secret[each.key].id

  secret_string = jsonencode({
    username = local.db_creds.username
    password = local.db_creds.password
    host     = module.rds[each.key].db_address
  })
}