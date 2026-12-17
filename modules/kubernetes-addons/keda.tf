# ==============================================================================
# 🚀 KUBERNETES EVENT-DRIVEN AUTOSCALING (KEDA)
# ==============================================================================
# WHAT IS IT: KEDA is a purpose-built autoscaler that allows Kubernetes to scale 
# applications based on external metrics (AWS SQS, Prometheus, Cron Schedules).
# 
# WHY IT'S HERE: While standard HPA scales on CPU/Memory, KEDA introduces the 
# ability to "Scale to Zero" when there is no traffic, saving massive cloud costs, 
# and the ability to scale pre-emptively based on events instead of lagging CPU.
# 
# HOW TO USE IT: The application Helm charts have a built-in "Toggle Switch" in 
# their values.yaml to easily flip between standard HPA and KEDA ScaledObjects.
# ==============================================================================

resource "helm_release" "keda" {
  name             = "keda"
  repository       = "https://kedacore.github.io/charts"
  chart            = "keda"
  version          = "2.14.2"
  namespace        = "keda"
  create_namespace = true

  values = [
    <<-EOT
    resources:
      limits:
        cpu: 200m
        memory: 256Mi
      requests:
        cpu: 100m
        memory: 128Mi
    EOT
  ]
}
