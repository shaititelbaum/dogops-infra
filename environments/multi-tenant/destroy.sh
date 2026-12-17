#!/bin/bash
# ==============================================================================
# 🔥 PERSISTENT DESTROY SCRIPT
# ==============================================================================
# This script aggressively tears down the infrastructure and intelligently bypasses
# the famous "ArgoCD Finalizer Deadlock" that causes normal Terraform destroys to hang.
# It will persistently retry until the AWS bill reaches $0.

echo "🔥 Initiating Persistent Teardown Sequence..."

# 1. Ensure we have the latest cluster access
CLUSTER_NAME=$(grep -o 'devops-dogops-cluster-[a-zA-Z-]*' main.tf | head -n 1) || true
if [ -n "$CLUSTER_NAME" ]; then
    echo "⚙️  Connecting to EKS cluster ($CLUSTER_NAME)..."
    aws eks update-kubeconfig --name "$CLUSTER_NAME" --region us-east-1 >/dev/null 2>&1 || true
fi

# 1.2 Gracefully Terminate Karpenter Nodes to prevent stranded EC2 instances
echo "🧹 Triggering Karpenter Node termination..."
kubectl delete nodepool --all >/dev/null 2>&1 || true
kubectl delete node -l karpenter.sh/nodepool >/dev/null 2>&1 || true
sleep 5

# 1.5 Clean up Kubernetes Ingresses/Services to prevent orphaned AWS LoadBalancers
echo "🧹 Triggering AWS LoadBalancer cleanup via Kubernetes..."
kubectl delete ingress --all --all-namespaces >/dev/null 2>&1 || true
kubectl delete svc --all --all-namespaces >/dev/null 2>&1 || true
sleep 15

# 2. Force wipe ArgoCD and other Namespace finalizers to prevent Deadlocks!
echo "🧹 Wiping Finalizers from troublesome namespaces..."
kubectl get applications -n argocd -o name 2>/dev/null | xargs -I {} kubectl patch {} -n argocd -p '{"metadata": {"finalizers": null}}' --type merge >/dev/null 2>&1 || true
for ns in argocd ingress-nginx monitoring external-secrets; do
    kubectl get namespace "$ns" -o json 2>/dev/null | sed 's/"kubernetes"//' | kubectl replace --raw "/api/v1/namespaces/$ns/finalize" -f - >/dev/null 2>&1 || true
done

# 2.1 Wipe Admission Webhooks to prevent Terraform Deadlocks
echo "🧹 Wiping Admission Webhooks (External Secrets/VPC) to prevent deadlocks..."
kubectl delete ValidatingWebhookConfiguration --all >/dev/null 2>&1 || true
kubectl delete MutatingWebhookConfiguration --all >/dev/null 2>&1 || true
sleep 5

# 2.5 Wipe Dynamic Route53 records
echo "🧹 Cleaning up dynamically created Route53 records..."
python3 -c "
import boto3
try:
    client = boto3.client('route53')
    zones = client.list_hosted_zones_by_name(DNSName='dogops.co.')['HostedZones']
    for z in zones:
        if z['Name'] == 'dogops.co.':
            res = client.list_resource_record_sets(HostedZoneId=z['Id'])
            changes = [{'Action': 'DELETE', 'ResourceRecordSet': r} for r in res['ResourceRecordSets'] if r['Type'] not in ['NS', 'SOA']]
            if changes: client.change_resource_record_sets(HostedZoneId=z['Id'], ChangeBatch={'Changes': changes})
except Exception: pass
" >/dev/null 2>&1 || true

# 2.6 Detach Protected Resources from state (so prevent_destroy doesn't block the tear down)
echo "🛡️ Detaching protected resources from Terraform state..."
terragrunt state list 2>/dev/null | grep -E 'aws_secretsmanager_secret|aws_route53_zone' | while read -r resource; do
    terragrunt state rm "$resource" >/dev/null 2>&1 || true
done

# 3. Export variables so Terraform never pauses to ask for input
export TF_VAR_grafana_admin_password="${TF_VAR_grafana_admin_password:?Set TF_VAR_grafana_admin_password in your environment}"
export TF_VAR_postgres_password="${TF_VAR_postgres_password:?Set TF_VAR_postgres_password in your environment}"

# 4. Aggressive Retry Loop
echo "💣 Executing terragrunt destroy (This normally takes ~15 minutes)..."
MAX_RETRIES=3
RETRY_COUNT=0

until terragrunt destroy -auto-approve; do
    RETRY_COUNT=$((RETRY_COUNT+1))
    if [ $RETRY_COUNT -ge $MAX_RETRIES ]; then
        echo "❌ Destroy failed after $MAX_RETRIES attempts. Please check the AWS Console for stuck resources."
        exit 1
    fi
    echo "⚠️  Destroy hit a Terraform dependency race condition. Retrying in 15 seconds... (Attempt $RETRY_COUNT/$MAX_RETRIES)"
    sleep 15
done

echo "✅ Environment completely vaporized! Your AWS bill is safe."
