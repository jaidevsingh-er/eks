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
  vpc_cidr           = "10.1.0.0/16"
  availability_zones = ["us-east-1a", "us-east-1b", "us-east-1c"]
  private_subnet_cidrs = [
    "10.1.1.0/24",
    "10.1.2.0/24",
    "10.1.3.0/24"
  ]
  public_subnet_cidrs = [
    "10.1.101.0/24",
    "10.1.102.0/24",
    "10.1.103.0/24"
  ]
  cluster_version    = "1.29"
  
  # Node groups configuration - staging is 70% spot, 30% on-demand for realistic testing
  node_groups = {
    system = {
      name           = "system-group"
      min_size       = 1
      max_size       = 3
      desired_size   = 2
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"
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
      min_size       = 2
      max_size       = 8
      desired_size   = 3
      instance_types = ["t3.small", "t3.medium", "m5.large"]
      capacity_type  = "SPOT"
      disk_size      = 50
      labels = {
        workload = "application"
      }
    }
    on_demand = {
      name           = "on-demand-group"
      min_size       = 1
      max_size       = 3
      desired_size   = 1
      instance_types = ["m5.large"]
      capacity_type  = "ON_DEMAND"  # 30% on-demand for realistic behavior
      disk_size      = 50
      labels = {
        workload = "application"
        capacity = "on-demand"
      }
    }
  }
}
