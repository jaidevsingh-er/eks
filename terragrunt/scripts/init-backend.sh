#!/bin/bash

# Script to initialize AWS S3 backend for Terraform state
# Creates S3 buckets, DynamoDB table, and configures encryption

set -e

ENVIRONMENTS=("dev" "staging" "prod")
REGION="us-east-1"
PROJECT="eks-infra"

echo "=== Initializing Terraform Backend for EKS Infrastructure ==="
echo ""

# Check AWS CLI is installed
if ! command -v aws &> /dev/null; then
  echo "ERROR: AWS CLI is not installed. Please install it first."
  exit 1
fi

# Check if AWS credentials are configured
if ! aws sts get-caller-identity &> /dev/null; then
  echo "ERROR: AWS credentials are not configured. Please configure with 'aws configure'"
  exit 1
fi

ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
echo "Using AWS Account: $ACCOUNT_ID"
echo "Region: $REGION"
echo ""

# Create S3 buckets for each environment
echo "Creating S3 buckets..."
for env in "${ENVIRONMENTS[@]}"; do
  BUCKET_NAME="terraform-state-$env"
  
  if aws s3 ls "s3://$BUCKET_NAME" 2>/dev/null; then
    echo "✓ Bucket $BUCKET_NAME already exists"
  else
    echo "Creating bucket: $BUCKET_NAME"
    aws s3api create-bucket \
      --bucket "$BUCKET_NAME" \
      --region "$REGION" \
      $([ "$REGION" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=$REGION")
    
    # Enable versioning
    echo "Enabling versioning for $BUCKET_NAME"
    aws s3api put-bucket-versioning \
      --bucket "$BUCKET_NAME" \
      --versioning-configuration Status=Enabled
    
    # Block public access
    echo "Blocking public access to $BUCKET_NAME"
    aws s3api put-public-access-block \
      --bucket "$BUCKET_NAME" \
      --public-access-block-configuration \
        "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
    
    # Enable encryption
    echo "Enabling encryption for $BUCKET_NAME"
    aws s3api put-bucket-encryption \
      --bucket "$BUCKET_NAME" \
      --server-side-encryption-configuration '{
        "Rules": [{
          "ApplyServerSideEncryptionByDefault": {
            "SSEAlgorithm": "AES256"
          }
        }]
      }'
    
    # Enable logging
    echo "Enabling logging for $BUCKET_NAME"
    aws s3api put-bucket-logging \
      --bucket "$BUCKET_NAME" \
      --bucket-logging-status '{
        "LoggingEnabled": {
          "TargetBucket": "'$BUCKET_NAME'",
          "TargetPrefix": "logs/"
        }
      }' 2>/dev/null || true
    
    echo "✓ Bucket $BUCKET_NAME created and configured"
  fi
done

echo ""
echo "Creating DynamoDB table for state locking..."

# Create DynamoDB table for locking
TABLE_NAME="terraform-locks"

if aws dynamodb describe-table --table-name "$TABLE_NAME" --region "$REGION" 2>/dev/null; then
  echo "✓ DynamoDB table $TABLE_NAME already exists"
else
  echo "Creating DynamoDB table: $TABLE_NAME"
  aws dynamodb create-table \
    --table-name "$TABLE_NAME" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST \
    --region "$REGION"
  
  echo "Waiting for table to be active..."
  aws dynamodb wait table-exists \
    --table-name "$TABLE_NAME" \
    --region "$REGION"
  
  echo "✓ DynamoDB table $TABLE_NAME created"
fi

echo ""
echo "=== Backend Initialization Complete ==="
echo ""
echo "Next steps:"
echo "1. Update the 'bucket' value in terragrunt.hcl with your AWS account ID"
echo "2. Run: cd envs/dev/terraform && terragrunt init"
echo "3. Run: terragrunt plan"
echo "4. Run: terragrunt apply"
echo ""
echo "S3 Buckets created:"
for env in "${ENVIRONMENTS[@]}"; do
  echo "  - terraform-state-$env"
done
echo ""
echo "DynamoDB Table created:"
echo "  - terraform-locks"
