output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  value = module.eks.cluster_certificate_authority_data
}

output "oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "node_group_iam_role_name" {
  description = "IAM role name for the default node group"
  value       = module.eks.eks_managed_node_groups["dogops_nodes"].iam_role_name
}
