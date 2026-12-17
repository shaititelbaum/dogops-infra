# ==========================================
# 🚀 VPC NETWORK INFRASTRUCTURE
# ==========================================
# Explanation: Provisions the Virtual Private Cloud (VPC) providing secure
# network isolation. Features include:
# - Public subnets for load balancers
# - Private subnets for application workloads
# - NAT gateways allowing private instances to access the internet securely

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "devops-dogops-vpc-${var.environment}"
  cidr = var.vpc_cidr

  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  private_subnets = [cidrsubnet(var.vpc_cidr, 8, 3), cidrsubnet(var.vpc_cidr, 8, 4)]
  public_subnets  = [cidrsubnet(var.vpc_cidr, 8, 1), cidrsubnet(var.vpc_cidr, 8, 2)]

  enable_nat_gateway     = true
  single_nat_gateway     = false
  one_nat_gateway_per_az = true
  enable_vpn_gateway     = false

  tags = {
    Environment = var.environment
    Project     = "devops-dogops"
  }

  public_subnet_tags = {
    "kubernetes.io/role/elb" = "1"
  }

  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = "1"
    "karpenter.sh/discovery"          = "devops-dogops-cluster-${var.environment}"
  }
}