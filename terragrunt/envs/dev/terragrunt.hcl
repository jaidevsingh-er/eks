include "root" {
  path = find_in_parent_folders()
}

locals {
  env_vars = yamldecode(file("${get_terragrunt_dir()}/env.yaml"))
}

inputs = {
  aws_region         = "us-east-1"
  project            = "eks-infra"
  environment        = local.env_vars.name
  vpc_cidr           = "10.0.0.0/16"
  availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]
  private_subnet_cidrs = [
    "10.0.1.0/24",
    "10.0.2.0/24",
    "10.0.3.0/24"
  ]
  public_subnet_cidrs = [
    "10.0.101.0/24",
    "10.0.102.0/24",
    "10.0.103.0/24"
  ]
  cluster_version    = "1.29"
  
  # Node groups configuration - dev is 100% spot for cost optimization
  node_groups = {
    system = {
      name           = "system-group"
      min_size       = 1
      max_size       = 3
      desired_size   = 2
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"  # System components need stability
      disk_size      = 50
      labels = {
        workload = "system"
      }
      taints = [
        {
          key    = "dedicated"
          value  = "system"
          effect = "NO_SCHEDULE"
        }
      ]
    }
    app = {
      name           = "app-group"
      min_size       = 1
      max_size       = 5
      desired_size   = 2
      instance_types = ["t3.small", "t3.medium"]
      capacity_type  = "SPOT"  # 100% spot in dev for cost savings
      disk_size      = 50
      labels = {
        workload = "application"
      }
    }
  }
}
