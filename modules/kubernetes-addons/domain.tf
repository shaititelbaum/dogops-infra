resource "aws_route53_zone" "main" {
  name = "dogops.co"

  # IMPORTANT: Never delete this hosted zone, even during a full terraform destroy.
  # The nameservers assigned to this zone are permanently configured in GoDaddy.
  # If this zone were recreated, AWS would assign new nameservers and the domain
  # would stop working until GoDaddy is manually updated again.
  lifecycle {
    prevent_destroy = true
  }

  tags = {
    Environment = "Production"
    Project     = "DogOps"
  }
}

resource "aws_acm_certificate" "cert" {
  domain_name               = "dogops.co"
  subject_alternative_names = ["*.dogops.co"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }

  tags = {
    Environment = "Production"
    Project     = "DogOps"
  }
}

resource "aws_route53_record" "cert_validation" {
  count = 1

  allow_overwrite = true
  name            = tolist(aws_acm_certificate.cert.domain_validation_options)[0].resource_record_name
  records         = [tolist(aws_acm_certificate.cert.domain_validation_options)[0].resource_record_value]
  ttl             = 60
  type            = tolist(aws_acm_certificate.cert.domain_validation_options)[0].resource_record_type
  zone_id         = aws_route53_zone.main.zone_id
}

resource "aws_acm_certificate_validation" "cert_validation" {
  certificate_arn         = aws_acm_certificate.cert.arn
  validation_record_fqdns = [aws_route53_record.cert_validation[0].fqdn]
}

# =====================================================================
# 🌐 CLOUDFLARE TOGGLE (OPTIONAL / PRESENTATION SHOW-OFF)
# =====================================================================
# If var.use_cloudflare is set to true, Terraform fetches the CF token 
# from AWS Secrets Manager, and instructs ExternalDNS to stop routing 
# traffic to AWS Route53 and instantly shift global routing to Cloudflare 
# for Layer 7 DDoS protection.
data "aws_secretsmanager_secret_version" "cloudflare" {
  count     = var.use_cloudflare ? 1 : 0
  secret_id = "devops-dogops/global/cloudflare"
}

# התקנת ExternalDNS בקלאסטר כדי שייצר סאב-דומיינים אוטומטית לפי ה-Ingress
resource "helm_release" "external_dns" {
  name       = "external-dns"
  repository = "https://kubernetes-sigs.github.io/external-dns/"
  chart      = "external-dns"
  version    = "1.14.3"
  namespace  = "kube-system"

  values = [
    yamlencode({
      provider   = var.use_cloudflare ? "cloudflare" : "aws"
      txtOwnerId = "devops-dogops-cluster-${var.environment}"
      # אומר לתוכנה לחפש רק דומיינים שמסתיימים בכתובת שקנית
      domainFilters = ["dogops.co"]

      # If using Cloudflare, inject the API Token securely
      env = var.use_cloudflare ? [
        {
          name  = "CF_API_TOKEN"
          value = jsondecode(data.aws_secretsmanager_secret_version.cloudflare[0].secret_string)["token"]
        }
      ] : []

      serviceAccount = {
        create = true
        name   = "external-dns"
        annotations = var.use_cloudflare ? {} : {
          # הזרקת ההרשאה שייצרנו ב-IAM ישירות לפוד (Only needed for AWS Route53)
          "eks.amazonaws.com/role-arn" = module.external_dns_irsa_role.iam_role_arn
        }
      }
    })
  ]
}