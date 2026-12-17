#!/bin/bash

# Define the root directory of the infrastructure
ROOT_DIR="$HOME/github-projects/devops-dogops-infra"
ENVIRONMENTS=("test" "staging" "prod" "multi-tenant")

# Create the output directory
OUTPUT_DIR="$ROOT_DIR/test-result-output"
mkdir -p "$OUTPUT_DIR"

# Dummy variables to prevent terraform plan from prompting for input
DUMMY_VARS="-var=\"postgres_password=DummyPass123!\" -var=\"grafana_admin_password=DummyPass123!\""

echo "🚀 Starting Automated Infrastructure Dry-Run..."

# Loop through each environment
for ENV in "${ENVIRONMENTS[@]}"; do
  echo "--------------------------------------------------"
  echo "🔍 Scanning Environment: $ENV"
  
  # Define the output file path
  OUTPUT_FILE="$OUTPUT_DIR/${ENV}_plan_report.txt"
  
  # Navigate to the specific environment directory
  cd "$ROOT_DIR/environments/$ENV" || { echo "❌ Directory environments/$ENV not found!"; continue; }
  
  echo "⏳ Running Terragrunt Init..."
  echo "=== TERRAGRUNT INIT ($ENV) ===" > "$OUTPUT_FILE"
  terragrunt init >> "$OUTPUT_FILE" 2>&1

  echo "⏳ Running Terragrunt Validate..."
  echo -e "\n=== TERRAGRUNT VALIDATE ($ENV) ===" >> "$OUTPUT_FILE"
  terragrunt validate >> "$OUTPUT_FILE" 2>&1
  
  echo "⏳ Running Terragrunt Plan..."
  echo -e "\n=== TERRAGRUNT PLAN ($ENV) ===" >> "$OUTPUT_FILE"
  eval terragrunt plan $DUMMY_VARS >> "$OUTPUT_FILE" 2>&1
  
  echo "✅ Report for $ENV successfully generated!"
done

echo "--------------------------------------------------"
echo "🎉 Dry-Run complete! The files are waiting for you in the test-result-output directory:"
cd "$OUTPUT_DIR"
ls -l *_plan_report.txt