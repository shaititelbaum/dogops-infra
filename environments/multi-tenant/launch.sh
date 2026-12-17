#!/bin/bash
set -e

echo "🚀 Starting the DogOps Cloud Launch Sequence..."

# 1. Export required variables (Replace with actual secure passwords if needed)
export TF_VAR_grafana_admin_password="${TF_VAR_grafana_admin_password:?Set TF_VAR_grafana_admin_password in your environment}"

echo "🏗️  Phase 1: Initializing Terraform..."
terragrunt init

# 🌐 Route53 Hosted Zone Import (runs automatically every time)
# The Route53 zone has prevent_destroy=true, so it survives terraform destroy.
# However, after a destroy, Terraform loses its memory of the zone (state is wiped).
# This step checks if the zone already exists in AWS and imports it back into state,
# so Terraform always reuses the SAME zone with the SAME nameservers.
# This is what keeps GoDaddy permanently in sync — no manual intervention ever needed.
echo "🌐 Checking Route53 hosted zone for dogops.co..."
ZONE_ID=$(aws route53 list-hosted-zones-by-name --dns-name dogops.co --query 'HostedZones[?Name==`dogops.co.`].Id | [0]' --output text | sed 's|/hostedzone/||')
if [ -n "$ZONE_ID" ]; then
  echo "   ✅ Zone found ($ZONE_ID). Importing into Terraform state so nameservers are preserved..."
  terragrunt import module.kubernetes_addons.aws_route53_zone.main "$ZONE_ID" 2>/dev/null || echo "   ℹ️  Zone already in state, skipping import."
else
  echo "   ℹ️  No existing zone found. Terraform will create a new one."
fi

echo "🏠 Phase 2: Building the Foundation (VPC, EKS, RDS, S3)..."
echo "This will take about 15-20 minutes. Go grab a coffee!"
terragrunt apply -target=module.vpc -target=module.eks -target=module.rds -target=module.s3 -auto-approve

echo "💤 Phase 2 Complete! Giving the Kubernetes API 4 minutes to fully wake up and propagate DNS..."
sleep 240

echo "🔑 Updating local Kubeconfig for Kubernetes Addons..."
aws eks update-kubeconfig --name devops-dogops-cluster-multi-tenant --region us-east-1

echo "🎨 Phase 3: Painting the Walls (ArgoCD, External DNS, ACM Certificates)..."
terragrunt apply -auto-approve

echo "✅ Launch Sequence Complete! ArgoCD is now pulling your apps."
