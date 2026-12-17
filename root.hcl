# =====================================================================
# 🚀 TERRAGRUNT ROOT CONFIGURATION (DRY ARCHITECTURE)
# =====================================================================
# This file is the "Master Template" for the entire project.
# Instead of copy-pasting the S3 Backend and AWS Provider into every 
# single environment (test, staging, prod, multi-tenant), we define it 
# here EXACTLY ONCE. Terragrunt dynamically calculates the folder name 
# using path_relative_to_include() and injects it.
# =====================================================================

terraform {
  source = "${get_parent_terragrunt_dir()}//${path_relative_to_include()}"
}

remote_state {
  backend = "s3"
  config = {
    bucket         = "shai-devops-dogops-tfstate"
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "shai-devops-dogops-tflocks"
  }
}
