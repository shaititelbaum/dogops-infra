variable "environment" {
  description = "The environment name"
  type        = string
  default     = "staging"
}

variable "vpc_cidr" {
  description = "The CIDR block for the VPC"
  type        = string
  default     = "203.0.113.10/16"
}

variable "oidc_provider_arn" {
  description = "The OIDC Provider ARN from the EKS cluster"
  type        = string
}

variable "grafana_admin_password" {
  description = "The admin password for Grafana dashboard"
  type        = string
  sensitive   = true
}

variable "postgres_password" {
  description = "The database admin password for Postgres"
  type        = string
  sensitive   = true
}

variable "postgres_username" {
  description = "The administrator username for the PostgreSQL database"
  type        = string
  default     = "ShaiAdmin"
}

variable "domain_name" {
  description = "The root domain name for the cluster"
  type        = string
  default     = "dogops.co"
}

variable "vpc_id" {
  description = "The VPC ID from the vpc module"
  type        = string
}

variable "private_subnets" {
  description = "List of private subnet IDs"
  type        = list(string)
}

variable "db_host" {
  description = "The address of the database from the RDS module"
  type        = string
}

variable "app_images_bucket_arn" {
  description = "The ARN of the app images S3 bucket"
  type        = string
}

variable "enable_ebpf_observability" {
  description = "Toggle to turn on eBPF Zero-Code Observability (Pixie/Cilium) instead of traditional Application-Level Instrumentation"
  type        = bool
  default     = false
}

variable "node_group_iam_role_name" {
  description = "The IAM role name of the EKS node group"
  type        = string
}

variable "use_cloudflare" {
  description = "Toggle switch for routing DNS through Cloudflare instead of AWS Route 53"
  type        = bool
  default     = false
}