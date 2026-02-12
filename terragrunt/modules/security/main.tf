# Security Group for EKS Control Plane
resource "aws_security_group" "cluster" {
  name_prefix = "${var.project}-${var.environment}-eks-cluster-"
  description = "Security group for EKS cluster control plane"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project}-${var.environment}-eks-cluster-sg"
  }
}

# Allow control plane to receive communication from the worker nodes
resource "aws_security_group_rule" "cluster_ingress_workstation_https" {
  description              = "Allow workstation to communicate with the cluster API"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  cidr_blocks              = [var.vpc_cidr]
  security_group_id        = aws_security_group.cluster.id
}

# Allow control plane to reach nodes
resource "aws_security_group_rule" "cluster_egress" {
  description              = "Allow cluster to egress"
  type                     = "egress"
  from_port                = 0
  to_port                  = 65535
  protocol                 = "-1"
  cidr_blocks              = ["0.0.0.0/0"]
  security_group_id        = aws_security_group.cluster.id
}

# Security Group for EKS Worker Nodes
resource "aws_security_group" "node" {
  name_prefix = "${var.project}-${var.environment}-eks-node-"
  description = "Security group for EKS worker nodes"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.project}-${var.environment}-eks-node-sg"
  }
}

# Allow nodes to communicate with the cluster API
resource "aws_security_group_rule" "node_ingress_cluster_https" {
  description              = "Allow nodes to communicate with the cluster API"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.cluster.id
  security_group_id        = aws_security_group.node.id
}

# Allow nodes to communicate with each other
resource "aws_security_group_rule" "node_ingress_self" {
  description       = "Allow nodes to communicate with each other"
  type              = "ingress"
  from_port         = 0
  to_port           = 65535
  protocol          = "-1"
  self              = true
  security_group_id = aws_security_group.node.id
}

# Allow nodes to communicate with control plane
resource "aws_security_group_rule" "node_ingress_cluster_kubelet" {
  description              = "Allow worker Kubelets to communicate with the cluster API"
  type                     = "ingress"
  from_port                = 1025
  to_port                  = 65535
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.cluster.id
  security_group_id        = aws_security_group.node.id
}

# Allow node to reach cluster control plane
resource "aws_security_group_rule" "cluster_ingress_node_https" {
  description              = "Allow pods to communicate with the cluster API"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.node.id
  security_group_id        = aws_security_group.cluster.id
}

# Allow nodes to reach external sources
resource "aws_security_group_rule" "node_egress" {
  description       = "Allow nodes to egress"
  type              = "egress"
  from_port         = 0
  to_port           = 65535
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.node.id
}

# Allow nodes to reach the internet (for image pulls, etc.)
resource "aws_security_group_rule" "node_ingress_http" {
  description       = "Allow nodes to receive HTTP"
  type              = "ingress"
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.node.id
}

resource "aws_security_group_rule" "node_ingress_https" {
  description       = "Allow nodes to receive HTTPS"
  type              = "ingress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
  security_group_id = aws_security_group.node.id
}
