locals {
  aws_region = "us-east-1"
  project    = "eks-infra"
  env        = yamldecode(file("${find_in_parent_folders("env.yaml")}"))
}

# Configure Terragrunt to automatically store tfstate in an S3 bucket
# The S3 bucket is created elsewhere
remote_state {
  backend = "s3"
  
  config = {
    encrypt        = true
    bucket         = "terraform-state-${local.env.name}"
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = local.aws_region
    dynamodb_table = "terraform-locks"
  }
  
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
}

# Generate provider configuration
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<-EOF
    terraform {
      required_version = ">= 1.0"
      required_providers {
        aws = {
          source  = "hashicorp/aws"
          version = "~> 5.0"
        }
      }
    }

    provider "aws" {
      region = var.aws_region

      default_tags {
        tags = {
          Project     = var.project
          Environment = var.environment
          ManagedBy   = "Terraform"
          CreatedAt   = formatdate("YYYY-MM-DD", timestamp())
        }
      }
    }
  EOF
}

# Generate variables file
generate "variables" {
  path      = "global_variables.tf"
  if_exists = "overwrite_terragrunt"

  contents = <<-EOF
    variable "aws_region" {
      description = "AWS region"
      type        = string
    }

    variable "project" {
      description = "Project name"
      type        = string
    }

    variable "environment" {
      description = "Environment name"
      type        = string
    }

    variable "vpc_cidr" {
      description = "VPC CIDR block"
      type        = string
    }

    variable "availability_zones" {
      description = "Availability zones"
      type        = list(string)
    }

    variable "private_subnet_cidrs" {
      description = "Private subnet CIDR blocks"
      type        = list(string)
    }

    variable "public_subnet_cidrs" {
      description = "Public subnet CIDR blocks"
      type        = list(string)
    }

    variable "cluster_version" {
      description = "Kubernetes version"
      type        = string
    }
  EOF
}
