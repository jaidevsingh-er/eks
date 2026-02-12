variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes version"
  type        = string
}

variable "node_role_arn" {
  description = "ARN of the IAM role for node groups"
  type        = string
}

variable "node_groups" {
  description = "Node group configuration"
  type = map(object({
    name           = string
    min_size       = number
    max_size       = number
    desired_size   = number
    instance_types = list(string)
    capacity_type  = string
    disk_size      = number
    labels         = optional(map(string))
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })))
  }))
}

variable "subnet_ids" {
  description = "List of subnet IDs to launch nodes in"
  type        = list(string)
}

variable "security_group_ids" {
  description = "List of security group IDs for nodes"
  type        = list(string)
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project" {
  description = "Project name"
  type        = string
}

variable "tags" {
  description = "Additional tags for resources"
  type        = map(string)
  default     = {}
}
