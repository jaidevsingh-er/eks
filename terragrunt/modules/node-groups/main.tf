# Key pair for SSH access to nodes (optional)
resource "aws_key_pair" "nodes" {
  key_name_prefix = "${var.project}-${var.environment}-node-"
  public_key      = tls_private_key.nodes.public_key_openssh

  tags = {
    Name = "${var.project}-${var.environment}-node-key"
  }
}

# Generate private key for nodes
resource "tls_private_key" "nodes" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

# Save private key locally (store securely)
resource "local_sensitive_file" "node_private_key" {
  filename        = "${path.module}/${var.project}-${var.environment}-node-key.pem"
  content         = tls_private_key.nodes.private_key_pem
  file_permission = "0600"
}

# Launch Template for Node Groups
resource "aws_launch_template" "nodes" {
  for_each      = var.node_groups
  name_prefix   = "${var.project}-${var.environment}-${each.value.name}-"
  image_id      = data.aws_ami.eks_optimized.id
  user_data     = base64encode(local.user_data)

  block_device_mappings {
    device_name = data.aws_ami.eks_optimized.root_device_name

    ebs {
      volume_size           = each.value.disk_size
      volume_type           = "gp3"
      delete_on_termination = true
      encrypted             = true
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
    instance_metadata_tags      = "enabled"
  }

  monitoring {
    enabled = true
  }

  tag_specifications {
    resource_type = "instance"

    tags = merge(
      {
        Name = "${var.project}-${var.environment}-${each.value.name}-node"
      },
      var.tags
    )
  }

  tag_specifications {
    resource_type = "volume"

    tags = merge(
      {
        Name = "${var.project}-${var.environment}-${each.value.name}-volume"
      },
      var.tags
    )
  }

  depends_on = [aws_security_group_rule.node_docker]
}

# Security Group Rule for Docker on node
resource "aws_security_group_rule" "node_docker" {
  description              = "Allow nodes to pull Docker images"
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  cidr_blocks              = ["0.0.0.0/0"]
  security_group_id        = var.security_group_ids[0]
}

# EKS Node Groups
resource "aws_eks_node_group" "nodes" {
  for_each           = var.node_groups
  cluster_name       = var.cluster_name
  node_group_name    = each.value.name
  node_role_arn      = var.node_role_arn
  subnet_ids         = var.subnet_ids
  version            = var.cluster_version
  capacity_type      = each.value.capacity_type
  disk_size          = each.value.disk_size

  scaling_config {
    desired_size = each.value.desired_size
    max_size     = each.value.max_size
    min_size     = each.value.min_size
  }

  launch_template {
    id      = aws_launch_template.nodes[each.key].id
    version = aws_launch_template.nodes[each.key].latest_version_number
  }

  labels = merge(
    {
      "NodeGroup" = each.value.name
    },
    each.value.labels != null ? each.value.labels : {}
  )

  dynamic "taint" {
    for_each = each.value.taints != null ? each.value.taints : []
    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  tags = merge(
    {
      Name = "${var.project}-${var.environment}-${each.value.name}"
    },
    var.tags
  )

  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }

  depends_on = [
    aws_launch_template.nodes
  ]
}

# Auto Scaling Group Tags for Cluster Autoscaler
resource "aws_autoscaling_group_tag" "cluster_autoscaler" {
  for_each = var.node_groups

  autoscaling_group_name = aws_eks_node_group.nodes[each.key].resources[0].autoscaling_groups[0].name

  tag {
    key                 = "k8s.io/cluster-autoscaler/${var.cluster_name}"
    value               = "owned"
    propagate_at_launch = false
  }
}

resource "aws_autoscaling_group_tag" "cluster_autoscaler_enabled" {
  for_each = var.node_groups

  autoscaling_group_name = aws_eks_node_group.nodes[each.key].resources[0].autoscaling_groups[0].name

  tag {
    key                 = "k8s.io/cluster-autoscaler/enabled"
    value               = "true"
    propagate_at_launch = false
  }
}

# Get the latest EKS optimized AMI
data "aws_ami" "eks_optimized" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amazon-eks-node-${var.cluster_version}-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  user_data = <<-EOT
    #!/bin/bash
    set -ex
    /etc/eks/bootstrap.sh '${var.cluster_name}'
  EOT
}
