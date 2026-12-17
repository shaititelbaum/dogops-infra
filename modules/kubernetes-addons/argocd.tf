resource "kubernetes_namespace_v1" "argocd" {
  metadata {
    name = "argocd"
  }
}

# 1. שאיבת סוד הסלאק מאמזון
data "aws_secretsmanager_secret" "argocd_slack" {
  name = "devops-dogops/global/argocd-slack"
}
data "aws_secretsmanager_secret_version" "argocd_slack" {
  secret_id = data.aws_secretsmanager_secret.argocd_slack.id
}

# 2. שאיבת סוד ה-GitHub SSO מאמזון
data "aws_secretsmanager_secret" "github_oauth" {
  name = "devops-dogops/global/github-oauth"
}
data "aws_secretsmanager_secret_version" "github_oauth" {
  secret_id = data.aws_secretsmanager_secret.github_oauth.id
}

# 3. שאיבת סוד ה-GitHub PAT מאמזון
data "aws_secretsmanager_secret" "github_pat" {
  name = "devops-dogops/global/github-pat"
}
data "aws_secretsmanager_secret_version" "github_pat" {
  secret_id = data.aws_secretsmanager_secret.github_pat.id
}

locals {
  github_pat_token     = jsondecode(data.aws_secretsmanager_secret_version.github_pat.secret_string)["token"]
  slack_token          = jsondecode(data.aws_secretsmanager_secret_version.argocd_slack.secret_string)["slack-token"]
  github_client_id     = jsondecode(data.aws_secretsmanager_secret_version.github_oauth.secret_string)["client_id"]
  github_client_secret = jsondecode(data.aws_secretsmanager_secret_version.github_oauth.secret_string)["client_secret"]
}

resource "kubernetes_secret_v1" "github_repo_creds" {
  metadata {
    name      = "github-repo-creds"
    namespace = kubernetes_namespace_v1.argocd.metadata[0].name
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    url      = "https://github.com/shaititelbaum/devops-dogops-gitops.git"
    password = local.github_pat_token
    username = "shaititelbaum"
    type     = "git"
    project  = "default"
  }

  type = "Opaque"
}

resource "kubernetes_secret_v1" "github_app_repo_creds" {
  metadata {
    name      = "github-app-repo-creds"
    namespace = kubernetes_namespace_v1.argocd.metadata[0].name
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    url      = "https://github.com/shaititelbaum/devops-dogops-app.git"
    password = local.github_pat_token
    username = "shaititelbaum"
    type     = "git"
    project  = "default"
  }

  type = "Opaque"
}

resource "time_sleep" "wait_for_ingress" {
  depends_on      = [helm_release.ingress_nginx]
  create_duration = "45s"
}

resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = "7.7.22"
  namespace  = kubernetes_namespace_v1.argocd.metadata[0].name
  depends_on = [time_sleep.wait_for_ingress]

  values = [
    yamlencode({
      "server" : {
        "service" : {
          "type" : "ClusterIP"
        },
        "ingress" : {
          "enabled" : true,
          "ingressClassName" : "tailscale",
          "hostname" : "argocd",
          "tls" : [
            {
              "hosts" : ["argocd"]
            }
          ],
          "paths" : ["/"],
          "annotations" : {
          }
        }
      },
      "configs" : {
        "params" : {
          "server.insecure" : "true"
        },
        "cm" : {
          "url" : "https://argocd.tail8defb8.ts.net",
          "dex.config" : "connectors:\n  - type: github\n    id: github\n    name: GitHub\n    config:\n      clientID: \"${local.github_client_id}\"\n      clientSecret: \"${local.github_client_secret}\"\n"
        },
        "rbac" : {
          "policy.default" : "role:readonly",
          "scopes" : "[email, groups]",
          "policy.csv" : "g, admin@example.com, role:admin\ng, DogOps-Org:DevOps-Team, role:admin"
        }
      },
      "notifications" : {
        "secret" : {
          "items" : {
            "slack-token" : local.slack_token
          }
        },
        "notifiers" : {
          "service.slack" : "token: $slack-token"
        }
      }
    })
  ]
}

# ==============================================================================
# 🚀 ARCHITECTURAL PATTERN: THE GITOPS HANDOFF
# ==============================================================================
# Once Terraform finishes building the AWS Infrastructure (VPC, EKS, RDS, S3),
# it uses this null_resource to trigger ArgoCD. 
# Terraform steps back, and ArgoCD becomes the sole master of the cluster,
# pulling the appropriate root-app-${var.environment}.yaml dynamically.
# ==============================================================================
resource "null_resource" "argocd_root_app" {
  # חובה לציין את השם המלא של המשאב!
  depends_on = [helm_release.argocd, kubernetes_secret_v1.github_repo_creds, kubernetes_secret_v1.github_app_repo_creds]

  provisioner "local-exec" {
    command = "aws eks update-kubeconfig --name devops-dogops-cluster-${var.environment} --region us-east-1 && curl -s -H \"Authorization: token ${local.github_pat_token}\" https://raw.githubusercontent.com/shaititelbaum/devops-dogops-gitops/master/root-app-${var.environment}.yaml | kubectl apply -n argocd -f - && curl -s https://raw.githubusercontent.com/argoproj/argo-cd/stable/notifications_catalog/install.yaml | kubectl apply -n argocd -f -"
  }
} 