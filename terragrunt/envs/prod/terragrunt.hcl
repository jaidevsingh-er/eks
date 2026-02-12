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
  vpc_cidr           = "10.2.0.0/16"
  availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]
  private_subnet_cidrs = [
    "10.2.1.0/24",
    "10.2.2.0/24",
    "10.2.3.0/24"
  ]
  public_subnet_cidrs = [
    "10.2.101.0/24",
    "10.2.102.0/24",
    "10.2.103.0/24"
  ]
  cluster_version    = "1.29"
  
  # Node groups configuration - prod is 70% on-demand, 30% spot for stability
  node_groups = {
    system = {
      name           = "system-group"
      min_size       = 2
      max_size       = 5
      desired_size   = 3
      instance_types = ["m5.large"]
      capacity_type  = "ON_DEMAND"  # System components always on-demand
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
      min_size       = 3
      max_size       = 10
      desired_size   = 5
      instance_types = ["m5.large", "m5.xlarge", "c5.large"]
      capacity_type  = "ON_DEMAND"  # 70% on-demand for stability
      disk_size      = 100
      labels = {
        workload = "application"
        capacity = "on-demand"
      }
    }
    spot = {
      name           = "spot-group"
      min_size       = 1
      max_size       = 5
      desired_size   = 2
      instance_types = ["m5.large", "m5.xlarge", "c5.large"]
      capacity_type  = "SPOT"  # 30% spot for cost optimization
      disk_size      = 100
      labels = {
        workload = "application"
        capacity = "spot"
      }
    }
  }
}
