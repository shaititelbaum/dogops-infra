#!/bin/bash
set -e

echo "📋 Starting the DogOps Dry-Run Plan..."

# 1. Export required variables (Replace with actual secure passwords if needed)
export TF_VAR_grafana_admin_password="${TF_VAR_grafana_admin_password:?Set TF_VAR_grafana_admin_password in your environment}"
export TF_VAR_postgres_password="${TF_VAR_postgres_password:?Set TF_VAR_postgres_password in your environment}"

echo "🏗️  Phase 1: Initializing Terraform..."
terragrunt init

echo "🔍 Phase 2: Generating the Foundation Plan (VPC, EKS, RDS, S3)..."
echo "Note: We use -target to deliberately bypass the Kubernetes Addons during the Day-0 plan phase."
terragrunt plan -target=module.vpc -target=module.eks -target=module.rds -target=module.s3

echo "✅ Dry-run complete. Review the plan above. If it looks good, you can run ./launch.sh!"
