# ==========================================
# 🚀 KARPENTER SPOT NODEPOOL
# ==========================================
# Explanation: Tells Karpenter exactly how to buy EC2 instances.
# We configure it to aggressively use 'spot' instances to save 70-90% on costs.
# When KEDA scales the pods down at night, Karpenter's 'WhenUnderutilized' policy
# will completely terminate these instances, dropping cloud costs to $0.

resource "null_resource" "karpenter_crds" {
  provisioner "local-exec" {
    command = <<-EOT
      aws eks update-kubeconfig --name devops-dogops-cluster-${var.environment} --region us-east-1
      cat <<EOF | kubectl apply -f -
      apiVersion: karpenter.k8s.aws/v1beta1
      kind: EC2NodeClass
      metadata:
        name: default
      spec:
        amiFamily: AL2023
        amiSelectorTerms:
          - id: "ami-0d999941360091a98"

        role: "karpenter-node-role-${var.environment}"
        subnetSelectorTerms:
          - tags:
              karpenter.sh/discovery: "devops-dogops-cluster-${var.environment}"
        securityGroupSelectorTerms:
          - tags:
              karpenter.sh/discovery: "devops-dogops-cluster-${var.environment}"
      ---
      apiVersion: karpenter.sh/v1beta1
      kind: NodePool
      metadata:
        name: default
      spec:
        template:
          spec:
            requirements:
              - key: kubernetes.io/arch
                operator: In
                values: ["amd64"]
              - key: karpenter.sh/capacity-type
                operator: In
                values: ["spot", "on-demand"]
              - key: karpenter.k8s.aws/instance-category
                operator: In
                values: ["c", "m", "r", "t"]
            nodeClassRef:
              apiVersion: karpenter.k8s.aws/v1beta1
              kind: EC2NodeClass
              name: default
        limits:
          cpu: 1000
        disruption:
          consolidationPolicy: WhenUnderutilized
          expireAfter: 720h
      EOF
    EOT
  }
}
