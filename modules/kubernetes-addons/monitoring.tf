resource "kubernetes_namespace_v1" "monitoring" {
  metadata {
    name = "monitoring"
  }
}

resource "helm_release" "prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "58.2.2"
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name

  depends_on = [kubernetes_storage_class_v1.ebs_gp3]

  values = [
    yamlencode({
      grafana = {
        adminPassword = var.grafana_admin_password
        ingress = {
          enabled          = true
          ingressClassName = "tailscale"
          hosts            = ["grafana"]
          tls = [
            {
              hosts = ["grafana"]
            }
          ]
        }
        persistence = {
          enabled     = true
          type        = "pvc"
          accessModes = ["ReadWriteOnce"]
          size        = "10Gi"
        }
        deploymentStrategy = {
          type = "Recreate"
        }
        additionalDataSources = [
          {
            name   = "Tempo"
            type   = "tempo"
            url    = "http://tempo.monitoring.svc.cluster.local:3100"
            access = "proxy"
          }
        ]
        # 👇 הבלוק החדש שמייבא אוטומטית את הדשבורד של Flask
        dashboardProviders = {
          "dashboardproviders.yaml" = {
            apiVersion = 1
            providers = [
              {
                name            = "default"
                orgId           = 1
                folder          = ""
                type            = "file"
                disableDeletion = false
                editable        = true
                options = {
                  path = "/var/lib/grafana/dashboards/default"
                }
              }
            ]
          }
        }
        dashboards = {
          default = {
            flask-metrics = {
              gnetId     = 15311
              revision   = 1
              datasource = "Prometheus"
            }
            # 👇 הוספת הלוח המותאם אישית שלנו ישירות מקובץ ה-JSON
            dogops-business = {
              json = file("${path.module}/dogops-dashboard.json")
            }
          }
        }
      }

      prometheus = {
        ingress = {
          enabled          = true
          ingressClassName = "tailscale"
          hosts            = ["prometheus"]
          tls = [
            {
              hosts = ["prometheus"]
            }
          ]
        }
        prometheusSpec = {
          serviceMonitorNamespaceSelector = {}
          storageSpec = {
            volumeClaimTemplate = {
              spec = {
                accessModes = ["ReadWriteOnce"]
                resources = {
                  requests = {
                    storage = "30Gi"
                  }
                }
              }
            }
          }
        }
      }

      alertmanager = {
        alertmanagerSpec = {
          secrets = ["slack-webhook-secret"]
        }
        config = {
          global = {
            slack_api_url_file = "/etc/alertmanager/secrets/slack-webhook-secret/url"
          }
          route = {
            group_by        = ["namespace", "alertname"]
            group_wait      = "30s"
            group_interval  = "5m"
            repeat_interval = "12h"
            receiver        = "slack-notifications"
          }
          receivers = [
            {
              name = "null"
            },
            {
              name = "slack-notifications"
              slack_configs = [
                {
                  channel       = "#alerts"
                  send_resolved = true
                  text          = "⚠️ *Alert:* {{ .CommonAnnotations.summary }}\n*Description:* {{ .CommonAnnotations.description }}\n*Severity:* {{ .CommonLabels.severity }}\n*Namespace:* {{ .CommonLabels.namespace }}"
                }
              ]
            }
          ]
        }
      }

      kubeControllerManager = {
        enabled = false
      }
      kubeScheduler = {
        enabled = false
      }
    })
  ]
}

# 👇 התקנת Prometheus Adapter לטובת Autoscaling עתידי
resource "helm_release" "prometheus_adapter" {
  name       = "prometheus-adapter"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "prometheus-adapter"
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name

  values = [
    yamlencode({
      prometheus = {
        url  = "http://kube-prometheus-stack-prometheus.monitoring.svc"
        port = 9090
      }
      rules = {
        default = true
      }
    })
  ]
}
# 👇 התקנת Grafana Tempo לטובת OpenTelemetry Tracing
resource "helm_release" "tempo" {
  name       = "tempo"
  repository = "https://grafana.github.io/helm-charts"
  chart      = "tempo"
  namespace  = kubernetes_namespace_v1.monitoring.metadata[0].name

  values = [
    yamlencode({
      traces = {
        otlp = {
          http = {
            enabled = true
          }
          grpc = {
            enabled = true
          }
        }
      }
    })
  ]
}
