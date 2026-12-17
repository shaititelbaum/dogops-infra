# =====================================================================
# 🚀 TERRAGRUNT INHERITANCE BLOCK
# =====================================================================
# This tiny block automatically searches up the directory tree to find 
# the master `root.hcl` file. It then inherits all the AWS login and S3 
# Backend logic so we never have to type it out here again!
# =====================================================================

include "root" {
  path = find_in_parent_folders("root.hcl")
}
