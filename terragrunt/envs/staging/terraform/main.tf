# VPC Module
module "vpc" {
  source = "../../modules/vpc"

  vpc_cidr               = var.vpc_cidr
  availability_zones     = var.availability_zones
  private_subnet_cidrs   = var.private_subnet_cidrs
  public_subnet_cidrs    = var.public_subnet_cidrs
  environment            = var.environment
  project                = var.project
  enable_nat_gateway     = true
  single_nat_gateway     = false
  enable_dns_hostnames   = true
  enable_dns_support     = true
}

# Security Module
module "security" {
  source = "../../modules/security"

  vpc_id      = module.vpc.vpc_id
  vpc_cidr    = var.vpc_cidr
  environment = var.environment
  project     = var.project
}

# EKS Module
module "eks" {
  source = "../../modules/eks"

  cluster_name                       = "${var.project}-${var.environment}-eks"
  cluster_version                    = var.cluster_version
  cluster_role_arn                   = aws_iam_role.cluster.arn
  subnet_ids                         = concat(module.vpc.public_subnet_ids, module.vpc.private_subnet_ids)
  security_group_ids                 = [module.security.cluster_security_group_id]
  environment                        = var.environment
  project                            = var.project
  enable_cluster_autoscaling         = true
  cluster_endpoint_private_access    = true
  cluster_endpoint_public_access     = true
  cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"]
  enable_control_plane_logging       = true
  log_retention_days                 = 30
}

# Node Groups Module
module "node_groups" {
  source = "../../modules/node-groups"

  cluster_name       = module.eks.cluster_id
  cluster_version    = var.cluster_version
  node_role_arn      = aws_iam_role.node_group.arn
  node_groups        = var.node_groups
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [module.security.node_security_group_id]
  environment        = var.environment
  project            = var.project
}
