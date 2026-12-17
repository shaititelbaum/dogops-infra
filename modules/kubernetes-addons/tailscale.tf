# modules/kubernetes-addons/tailscale.tf

# 1. שליפת הסוד מ-AWS Secrets Manager
data "aws_secretsmanager_secret" "tailscale" {
  name = "devops-dogops/global/tailscale"
}

data "aws_secretsmanager_secret_version" "tailscale_val" {
  secret_id = data.aws_secretsmanager_secret.tailscale.id
}

# 2. התקנת ה-Operator של Tailscale בתוך הקלאסטר
resource "helm_release" "tailscale_operator" {
  name             = "tailscale-operator"
  repository       = "https://pkgs.tailscale.com/helmcharts"
  chart            = "tailscale-operator"
  namespace        = "tailscale"
  create_namespace = true

  values = [
    yamlencode({
      oauth = {
        clientId     = jsondecode(data.aws_secretsmanager_secret_version.tailscale_val.secret_string)["client_id"]
        clientSecret = jsondecode(data.aws_secretsmanager_secret_version.tailscale_val.secret_string)["client_secret"]
      }
    })
  ]
}