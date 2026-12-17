# ==========================================
# 💾 DEFAULT STORAGE CLASS (EBS CSI)
# ==========================================
# Explanation: AWS EKS no longer provides a default StorageClass out of the box.
# We explicitly create a 'gp3' storage class and mark it as default.
# This ensures that any pod requesting a PersistentVolumeClaim (like Prometheus/Grafana)
# will automatically get a gp3 SSD provisioned by the aws-ebs-csi-driver.

resource "kubernetes_storage_class_v1" "ebs_gp3" {
  metadata {
    name = "gp3"
    annotations = {
      "storageclass.kubernetes.io/is-default-class" = "true"
    }
  }
  storage_provisioner    = "ebs.csi.aws.com"
  volume_binding_mode    = "WaitForFirstConsumer"
  allow_volume_expansion = true
  parameters = {
    type = "gp3"
  }
}
