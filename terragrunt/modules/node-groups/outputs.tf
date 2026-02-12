output "node_groups" {
  description = "EKS node group resources"
  value       = aws_eks_node_group.nodes
}

output "launch_templates" {
  description = "Launch template resources for node groups"
  value       = aws_launch_template.nodes
}

output "node_private_key_path" {
  description = "Path to the private key for nodes"
  value       = local_sensitive_file.node_private_key.filename
}
