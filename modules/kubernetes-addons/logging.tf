resource "helm_release" "fluent_bit" {
  name             = "aws-for-fluent-bit"
  repository       = "https://aws.github.io/eks-charts"
  chart            = "aws-for-fluent-bit"
  namespace        = "kube-system"
  create_namespace = false

  values = [
    yamlencode({
      cloudWatchLogs = {
        enabled         = true
        region          = "us-east-1"
        logGroupName    = "/aws/eks/devops-dogops-cluster-${var.environment}/logs"
        autoCreateGroup = true
      }
    })
  ]
}

resource "aws_iam_role_policy_attachment" "eks_cloudwatch_logs" {
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  role       = var.node_group_iam_role_name
}

resource "aws_iam_role_policy_attachment" "karpenter_cloudwatch_logs" {
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
  role       = "karpenter-node-role-${var.environment}"
}