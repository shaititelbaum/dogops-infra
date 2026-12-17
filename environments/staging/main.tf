# ==============================================================================
# 🏢 ARCHITECTURAL PARADIGM: HARD ISOLATION (Enterprise Standard)
# ==============================================================================
# This environment provisions a completely isolated EKS Cluster, VPC, Database,
# and S3 bucket specifically for Staging. By keeping Staging and Prod in separate
# physical clusters, we ensure that a catastrophic failure or bad EKS upgrade 
# in Staging can never affect Production pods (Zero Blast Radius).
# ==============================================================================

module "vpc" {
  source = "../../modules/vpc"

  environment = "staging"
  vpc_cidr    = "10.2.0.0/16"
}

data "aws_secretsmanager_secret_version" "postgres_master" {
  secret_id = "devops-dogops/global/postgres-master"
}

locals {
  db_creds = jsondecode(data.aws_secretsmanager_secret_version.postgres_master.secret_string)
}

module "rds" {
  source = "../../modules/rds"

  environment       = "staging"
  vpc_id            = module.vpc.vpc_id
  private_subnets   = module.vpc.private_subnets
  vpc_cidr          = "10.2.0.0/16"
  postgres_password = local.db_creds.password
  postgres_username = local.db_creds.username
}

module "s3" {
  source = "../../modules/s3"

  environment = "staging"
}

module "eks" {
  source = "../../modules/eks"

  environment        = "staging"
  vpc_id             = module.vpc.vpc_id
  private_subnets    = module.vpc.private_subnets
  node_instance_type = "t3.medium"
}

module "kubernetes_addons" {
  source = "../../modules/kubernetes-addons"

  environment              = "staging"
  vpc_cidr                 = "10.2.0.0/16"
  vpc_id                   = module.vpc.vpc_id
  private_subnets          = module.vpc.private_subnets
  db_host                  = module.rds.db_address
  app_images_bucket_arn    = module.s3.bucket_arn
  oidc_provider_arn        = module.eks.oidc_provider_arn
  node_group_iam_role_name = module.eks.node_group_iam_role_name

  grafana_admin_password = var.grafana_admin_password
  postgres_password      = local.db_creds.password
  postgres_username      = local.db_creds.username
  domain_name            = "dogops.co"
}