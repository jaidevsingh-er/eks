#!/bin/bash

# Script to validate the EKS Terraform setup
# Checks for required tools and configuration

set -e

ERRORS=0

echo "=== EKS Infrastructure Setup Validation ==="
echo ""

# Check for required tools
REQUIRED_TOOLS=("terraform" "terragrunt" "aws" "kubectl")

echo "Checking required tools..."
for tool in "${REQUIRED_TOOLS[@]}"; do
  if command -v "$tool" &> /dev/null; then
    VERSION=$($tool version 2>/dev/null | head -n 1 || echo "unknown")
    echo "✓ $tool: $VERSION"
  else
    echo "✗ $tool: NOT FOUND"
    ERRORS=$((ERRORS + 1))
  fi
done

echo ""
echo "Checking AWS configuration..."

# Check AWS CLI configuration
if aws sts get-caller-identity &> /dev/null; then
  ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
  IDENTITY=$(aws sts get-caller-identity --query Arn --output text)
  echo "✓ AWS credentials configured"
  echo "  Account: $ACCOUNT"
  echo "  Identity: $IDENTITY"
else
  echo "✗ AWS credentials not configured"
  ERRORS=$((ERRORS + 1))
fi

echo ""
echo "Checking directory structure..."

REQUIRED_DIRS=(
  "modules/vpc"
  "modules/eks"
  "modules/node-groups"
  "modules/security"
  "envs/dev/terraform"
  "envs/staging/terraform"
  "envs/prod/terraform"
)

for dir in "${REQUIRED_DIRS[@]}"; do
  if [ -d "$dir" ]; then
    echo "✓ $dir"
  else
    echo "✗ $dir: MISSING"
    ERRORS=$((ERRORS + 1))
  fi
done

echo ""
echo "Checking required files..."

REQUIRED_FILES=(
  "terragrunt.hcl"
  "modules/vpc/main.tf"
  "modules/eks/main.tf"
  "modules/node-groups/main.tf"
  "envs/dev/terragrunt.hcl"
  "envs/staging/terragrunt.hcl"
  "envs/prod/terragrunt.hcl"
)

for file in "${REQUIRED_FILES[@]}"; do
  if [ -f "$file" ]; then
    echo "✓ $file"
  else
    echo "✗ $file: MISSING"
    ERRORS=$((ERRORS + 1))
  fi
done

echo ""
echo "Validating Terraform configuration..."

# Validate terraform files
if terraform validate modules/vpc &>/dev/null; then
  echo "✓ VPC module: valid"
else
  echo "✗ VPC module: validation failed"
  ERRORS=$((ERRORS + 1))
fi

if terraform validate modules/eks &>/dev/null; then
  echo "✓ EKS module: valid"
else
  echo "✗ EKS module: validation failed"
  ERRORS=$((ERRORS + 1))
fi

if terraform validate modules/node-groups &>/dev/null; then
  echo "✓ Node-groups module: valid"
else
  echo "✗ Node-groups module: validation failed"
  ERRORS=$((ERRORS + 1))
fi

if terraform validate modules/security &>/dev/null; then
  echo "✓ Security module: valid"
else
  echo "✗ Security module: validation failed"
  ERRORS=$((ERRORS + 1))
fi

echo ""
echo "=== Validation Results ==="

if [ $ERRORS -eq 0 ]; then
  echo "✓ All checks passed!"
  echo ""
  echo "Next steps:"
  echo "1. Create S3 backend: ./scripts/init-backend.sh"
  echo "2. Initialize Terragrunt: cd envs/dev/terraform && terragrunt init"
  echo "3. Plan deployment: terragrunt plan"
  echo "4. Apply configuration: terragrunt apply"
  exit 0
else
  echo "✗ $ERRORS error(s) found. Please fix them before proceeding."
  exit 1
fi
