# ==========================================
# 🚀 ELASTIC KUBERNETES SERVICE (EKS)
# ==========================================
# Explanation: Configures the core EKS cluster and its compute resources.
# - Managed Node Groups provide a stable baseline of worker nodes.
# - OIDC provider enables IAM Roles for Service Accounts (IRSA) for secure access.
# - Karpenter integration provides rapid, just-in-time cluster autoscaling.

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 20.0"

  cluster_name    = "devops-dogops-cluster-${var.environment}"
  cluster_version = "1.36"

  vpc_id     = var.vpc_id
  subnet_ids = var.private_subnets

  cluster_endpoint_public_access = true

  # 👇 השורה החדשה שמדליקה את ה-OIDC/IRSA בקלאסטר
  enable_irsa                              = true
  enable_cluster_creator_admin_permissions = true
  iam_role_use_name_prefix                 = false

  cluster_addons = {
    aws-ebs-csi-driver = {
      most_recent = true
    }
  }

  eks_managed_node_groups = {
    dogops_nodes = {
      iam_role_use_name_prefix = false
      ami_type                 = "AL2023_x86_64_STANDARD"
      instance_types           = [var.node_instance_type]

      min_size     = 3
      max_size     = 5
      desired_size = 3

      iam_role_additional_policies = {
        AmazonSSMManagedInstanceCore = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
        AmazonEBSCSIDriverPolicy     = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
      }
    }
  }

  node_security_group_additional_rules = {
    ingress_cluster_to_node_all = {
      description                   = "Cluster API and Fargate to node all ports/protocols"
      protocol                      = "-1"
      from_port                     = 0
      to_port                       = 0
      type                          = "ingress"
      source_cluster_security_group = true
    }
    # Allow NGINX ingress controller to reach frontend pods on port 80
    ingress_node_to_node_http = {
      description = "Node to node HTTP port 80 for ingress routing"
      protocol    = "tcp"
      from_port   = 80
      to_port     = 80
      type        = "ingress"
      self        = true
    }
    # Allow NGINX ingress controller to reach backend pods on port 5000
    ingress_node_to_node_backend = {
      description = "Node to node backend port 5000 for ingress routing"
      protocol    = "tcp"
      from_port   = 5000
      to_port     = 5000
      type        = "ingress"
      self        = true
    }
  }


  # 👇 תגיות לקבוצת האבטחה כדי שקרפנטר יוכל לחבר שרתים חדשים לקלאסטר
  node_security_group_tags = {
    "karpenter.sh/discovery" = "devops-dogops-cluster-${var.environment}"
  }

  # 👇 הגדרת פרופיל Fargate שיריץ אך ורק את הפודים של קרפנטר עצמו
  fargate_profiles = {
    karpenter = {
      selectors = [
        { namespace = "karpenter" }
      ]
    }
  }

  # 👇 אישור לשרתי ה-EC2 החדשים שקרפנטר מרים להתחבר לקלאסטר כ-Nodes
  access_entries = {
    karpenter_nodes = {
      principal_arn = module.karpenter.node_iam_role_arn
      type          = "EC2_LINUX"
    }
  }

  tags = {
    Environment = var.environment
    Project     = "devops-dogops"
  }
}

# 👇 התקנת ה-Controller של Karpenter
resource "helm_release" "karpenter" {
  namespace        = "karpenter"
  create_namespace = true
  name             = "karpenter"
  repository       = "oci://public.ecr.aws/karpenter"
  chart            = "karpenter"
  version          = "0.37.0"

  values = [
    yamlencode({
      settings = {
        clusterName       = module.eks.cluster_name
        interruptionQueue = module.karpenter.queue_name
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = module.karpenter.iam_role_arn
        }
      }
    })
  ]
}

# 3. הגדרת ההרשאות של Karpenter מול ה-API של AWS
module "karpenter" {
  source  = "terraform-aws-modules/eks/aws//modules/karpenter"
  version = "~> 20.0"

  cluster_name = "devops-dogops-cluster-${var.environment}"

  # יצירת תפקיד (Role) לשרתים החדשים שקרפנטר יקים
  create_node_iam_role          = true
  node_iam_role_name            = "karpenter-node-role-${var.environment}"
  node_iam_role_use_name_prefix = false

  # חיבור ההרשאות לפוד של קרפנטר עצמו (שיושב ב-Fargate) דרך IRSA
  enable_irsa                     = true
  irsa_oidc_provider_arn          = module.eks.oidc_provider_arn
  irsa_namespace_service_accounts = ["karpenter:karpenter"]

  create_access_entry = false
}