# ==============================================================================
# 🔮 FUTURE ARCHITECTURE: eBPF ZERO-CODE OBSERVABILITY (DORMANT)
# ==============================================================================
# This resource uses eBPF (Extended Berkeley Packet Filter) to provide deep,
# kernel-level observability into the cluster without needing to monkey-patch
# the application code with OpenTelemetry SDKs.
# 
# How to switch to this:
# 1. In your environment's main.tf (e.g. multi-tenant/main.tf), set:
#      enable_ebpf_observability = true
# 2. You can then safely remove OpenTelemetry dependencies from the Python app
#    and turn off Promtail in logging.tf, as eBPF will natively intercept all 
#    network and log data at the kernel level.
# ==============================================================================

resource "helm_release" "pixie" {
  count = var.enable_ebpf_observability ? 1 : 0

  name       = "pixie"
  repository = "https://pixie-operator-charts.storage.googleapis.com"
  chart      = "pixie-operator"
  version    = "0.2.14" # Stable version for eBPF observability

  namespace        = "pl"
  create_namespace = true

  # Set basic values required to run the operator
  values = [
    yamlencode({
      deployKey   = "dormant-placeholder-key"
      clusterName = "devops-dogops-cluster-${var.environment}"
    })
  ]
}
