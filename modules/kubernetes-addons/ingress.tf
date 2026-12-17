resource "kubernetes_namespace_v1" "ingress" {
  metadata {
    name = "ingress-nginx"
  }
}

resource "helm_release" "ingress_nginx" {
  name       = "ingress-nginx"
  repository = "https://kubernetes.github.io/ingress-nginx"
  chart      = "ingress-nginx"
  version    = "4.10.1"
  namespace  = kubernetes_namespace_v1.ingress.metadata[0].name

  # 👇 הגישה המודרנית והנקייה: כתיבת ההגדרות כ-YAML אמיתי
  values = [
    yamlencode({
      controller = {
        service = {
          annotations = {
            "service.beta.kubernetes.io/aws-load-balancer-type"      = "nlb"
            "service.beta.kubernetes.io/aws-load-balancer-ssl-cert"  = "arn:aws:acm:us-east-1:123456789012:certificate/00000000-0000-0000-0000-000000000000"
            "service.beta.kubernetes.io/aws-load-balancer-ssl-ports" = "443"
          }
          targetPorts = {
            https = "http" # ה-NLB פותח את ההצפנה ומעביר טקסט רגיל ל-NGINX
          }
        }
      }
    })
  ]
}