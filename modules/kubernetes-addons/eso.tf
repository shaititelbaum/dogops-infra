# ==========================================
# 🚀 EXTERNAL SECRETS OPERATOR
# ==========================================
# Explanation: Connects Kubernetes with external secret management systems.
# By installing ESO, we can sync secrets from AWS Secrets Manager directly
# into Kubernetes Secrets, keeping sensitive credentials completely out of Git.

# יצירת Namespace ייעודי עבור ה-Operator של הסודות
resource "kubernetes_namespace_v1" "external_secrets" {
  metadata {
    name = "external-secrets"
  }
}

resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"
  version    = "0.14.2"
  namespace  = kubernetes_namespace_v1.external_secrets.metadata[0].name

  values = [
    yamlencode({
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.external_secrets_irsa_role.iam_role_arn
        }
      }
    })
  ]
}

resource "kubernetes_manifest" "aws_cluster_secret_store" {
  manifest = {
    apiVersion = "external-secrets.io/v1beta1"
    kind       = "ClusterSecretStore"
    metadata = {
      name = "aws-secret-store"
    }
    spec = {
      provider = {
        aws = {
          service = "SecretsManager"
          region  = "us-east-1"
          auth = {
            jwt = {
              serviceAccountRef = {
                name      = "external-secrets"
                namespace = "external-secrets"
              }
            }
          }
        }
      }
    }
  }

  depends_on = [
    helm_release.external_secrets
  ]
}
