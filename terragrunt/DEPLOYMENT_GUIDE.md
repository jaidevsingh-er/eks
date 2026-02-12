# EKS Infrastructure - Quick Deployment Guide

## 📋 Pre-Deployment Checklist

- [ ] Terragrunt installed (`terragrunt -v`)
- [ ] Terraform >= 1.0 installed (`terraform -v`)
- [ ] AWS CLI installed and configured (`aws sts get-caller-identity`)
- [ ] kubectl installed (`kubectl version --client`)
- [ ] Git cloned the infrastructure code
- [ ] AWS account with appropriate permissions

## 🚀 Deployment Steps

### Step 1: Validate Setup (2 min)

```bash
cd /Users/jaidevsingh/github/eks/terragrunt

# Run validation script
./scripts/validate.sh
```

Expected output:
```
✓ terraform: Terraform v1.x.x
✓ terragrunt: v0.x.x
✓ aws: aws-cli/2.x.x
✓ kubectl: Client Version: v1.xx.x
✓ All checks passed!
```

### Step 2: Initialize Backend (3-5 min)

Creates S3 buckets for state management and DynamoDB for locking.

```bash
cd /Users/jaidevsingh/github/eks/terragrunt

# Run backend initialization
./scripts/init-backend.sh
```

This creates:
- `terraform-state-dev` S3 bucket
- `terraform-state-staging` S3 bucket
- `terraform-state-prod` S3 bucket
- `terraform-locks` DynamoDB table

### Step 3: Deploy DEV environment (8-12 min)

```bash
cd /Users/jaidevsingh/github/eks/terragrunt/envs/dev/terraform

# Initialize Terragrunt
terragrunt init

# Review changes
terragrunt plan

# Apply infrastructure
terragrunt apply

# Wait for cluster to be ready (5-10 minutes)
```

**What gets created:**
- VPC with 3 AZs (10.0.0.0/16)
- Public & private subnets
- NAT gateways & Internet Gateway
- EKS control plane (Kubernetes 1.29)
- 2 node groups (system + app)
- Security groups & IAM roles
- CloudWatch logs

### Step 4: Configure kubectl (1 min)

```bash
# Using the make target
cd /Users/jaidevsingh/github/eks/terragrunt
make kubeconfig ENV=dev

# OR manually
aws eks update-kubeconfig \
  --region us-east-1 \
  --name eks-infra-dev-eks

# Verify
kubectl get nodes
kubectl get pods -A
```

### Step 5: Deploy STAGING environment (8-12 min)

```bash
cd /Users/jaidevsingh/github/eks/terragrunt/envs/staging/terraform
terragrunt init
terragrunt plan
terragrunt apply

# Update kubeconfig
make kubeconfig ENV=staging
```

Staging has:
- 70% Spot instances (cost optimization)
- 30% On-demand instances (stability)
- 3 node groups (system + app + on-demand)
- Higher autoscaling limits

### Step 6: Deploy PROD environment (8-12 min)

```bash
cd /Users/jaidevsingh/github/eks/terragrunt/envs/prod/terraform
terragrunt init
terragrunt plan
terragrunt apply

# Update kubeconfig
make kubeconfig ENV=prod
```

Production has:
- 70% On-demand instances (stability)
- 30% Spot instances (cost)
- More resources allocated
- Stricter HA requirements

## 📊 Total Deployment Time

- **Backend Setup**: 5 minutes
- **DEV Cluster**: 12 minutes
- **STAGING Cluster**: 12 minutes
- **PROD Cluster**: 12 minutes
- **Total**: ~40 minutes for all 3 environments

## ✅ Verification

After deployment, verify each cluster:

```bash
# Get cluster info
kubectl cluster-info
kubectl get nodes
kubectl get nodes -L karpenter.sh/capacity-type,node.kubernetes.io/instance-type
kubectl get all -A

# Check node groups
aws eks describe-nodegroup \
  --cluster-name eks-infra-dev-eks \
  --nodegroup-name system-group

# View logs
aws logs tail /aws/eks/eks-infra-dev-eks/cluster --follow

# Test pod creation
kubectl run test-pod --image=nginx:latest -n default
kubectl get pod test-pod
kubectl delete pod test-pod
```

## 🔧 Common Terraform Commands

```bash
ENV=dev

# Plan changes
cd envs/$ENV/terraform
terragrunt plan

# Apply changes
terragrunt apply

# View outputs
terragrunt output

# Destroy environment (CAREFUL!)
terragrunt destroy

# List all resources
terragrunt state list

# Inspect specific resource
terragrunt state show 'aws_eks_cluster.main'

# Format code
terragrunt hclfmt ../..
```

## 📦 Using the Makefile

For easier deployment, use the provided Makefile:

```bash
cd /Users/jaidevsingh/github/eks/terragrunt

# Initialize environment
make init ENV=dev

# Plan changes
make plan ENV=dev

# Apply changes
make apply ENV=dev

# Destroy environment
make destroy ENV=dev

# Get kubeconfig
make kubeconfig ENV=dev

# Validate configuration
make validate ENV=dev

# Format Terraform files
make format

# View outputs
make output ENV=dev

# Deploy to all environments
make all-apply  # (be careful with this!)
```

## 🔑 SSH Access to Nodes

```bash
# Get node IP
kubectl get nodes -o wide

# Get private key from module output
PRIVATE_KEY_PATH=./modules/node-groups/eks-infra-dev-node-key.pem

# SSH to node
ssh -i $PRIVATE_KEY_PATH ec2-user@<NODE_IP>

# From Node, check logs
sudo tail -f /var/log/messages
sudo tail -f /var/log/pods/
```

## 🗑️ Cleanup (Destructive)

To remove all infrastructure:

```bash
ENV=prod

cd /Users/jaidevsingh/github/eks/terragrunt/envs/$ENV/terraform

# Confirm what will be deleted
terragrunt plan -destroy

# Delete all resources
terragrunt destroy

# Remove state files (optional)
aws s3 rm s3://terraform-state-$ENV --recursive
```

## 🐛 Troubleshooting

### Cluster API not accessible
```bash
# Check endpoint
aws eks describe-cluster \
  --name eks-infra-dev-eks \
  --query 'cluster.endpoint'

# Check security groups
aws ec2 describe-security-groups --group-ids <sg-id>
```

### Nodes not joining
```bash
# SSH to node and check bootstrap
sudo tail -f /var/log/messages

# Check IAM policies
aws iam get-user
```

### Pod can't reach API server
```bash
# Check DNS
kubectl get pods -n kube-system -l k8s-app=kube-dns
kubectl get svc -n kube-system

# Check subnet routing
aws ec2 describe-route-tables --subnet-ids <subnet-id>
```

## 📈 Post-Deployment Recommendations

1. **Install cluster essentials:**
   ```bash
   # Install Metrics Server
   kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
   
   # Install Cluster Autoscaler
   # (consider alternatives like Karpenter)
   ```

2. **Setup monitoring:**
   - CloudWatch Container Insights
   - Prometheus + Grafana
   - ELK stack for logging

3. **Configure networking:**
   - Install Calico for network policies
   - Setup DNS (CoreDNS is pre-installed)
   - Configure ingress controller

4. **Security hardening:**
   - Implement Pod Security Policies
   - Setup RBAC
   - Enable audit logging

5. **Cost optimization:**
   - Monitor CloudWatch metrics
   - Review Spot instance usage
   - Implement resource quotas

## 📚 Useful Resources

- [EKS Documentation](https://docs.aws.amazon.com/eks/)
- [Terragrunt Guide](https://terragrunt.gruntwork.io/)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [Kubernetes Official Docs](https://kubernetes.io/docs/)

## 📞 Support

If you encounter issues:

1. Check [README.md](./README.md) for detailed documentation
2. Review Terraform logs: `TF_LOG=DEBUG terragrunt plan`
3. Check AWS CloudTrail for API errors
4. Verify security group rules and network ACLs
5. Ensure IAM permissions are correct

---

**Happy Deploying! 🚀**
