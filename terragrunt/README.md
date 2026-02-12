# EKS Infrastructure with Terragrunt

A production-ready AWS EKS cluster infrastructure using Terraform and Terragrunt with support for multiple environments (dev, staging, prod).

## Architecture Overview

```
VPC (with public/private subnets across 3 AZs)
├── NAT Gateways (for private subnet egress)
├── Internet Gateway (for public subnet ingress)
├── Route Tables (public & private)
└── EKS Cluster
    ├── Control Plane (managed by AWS)
    ├── Node Groups
    │   ├── System Group (on-demand, taints for system workloads)
    │   ├── App Group (mixed spot/on-demand for applications)
    │   └── Spot Group (prod only, for cost optimization)
    └── Add-ons
        ├── VPC CNI
        ├── CoreDNS
        ├── kube-proxy
        └── EBS CSI Driver
```

## Directory Structure

```
terragrunt/
├── terragrunt.hcl              # Root Terragrunt configuration
├── modules/
│   ├── vpc/                    # VPC, subnets, NAT, IGW
│   ├── eks/                    # EKS control plane & add-ons
│   ├── node-groups/            # EKS node groups with spot support
│   └── security/               # Security groups for cluster & nodes
├── envs/
│   ├── dev/
│   │   ├── env.yaml           # Environment variables
│   │   ├── terragrunt.hcl      # Dev-specific config (100% spot)
│   │   └── terraform/
│   │       ├── variables.tf
│   │       ├── iam.tf
│   │       ├── main.tf
│   │       └── outputs.tf
│   ├── staging/               # (70% spot, 30% on-demand)
│   └── prod/                  # (30% spot, 70% on-demand)
└── shared/                    # Shared configuration files
```

## Prerequisites

1. **Terragrunt**: https://terragrunt.gruntwork.io/docs/getting-started/install/
2. **Terraform**: >= 1.0
3. **AWS CLI**: Configured with appropriate credentials
4. **kubectl**: For cluster management
5. **AWS Account**: With appropriate permissions

### AWS Permissions Required

The IAM user/role needs:
- EKS (create cluster, manage node groups, etc.)
- EC2 (VPC, subnets, security groups, IAM, etc.)
- CloudWatch (logs)
- IAM (create roles, policies, OpenID Connect providers)
- S3 (Terraform state bucket)
- DynamoDB (state locking)

## Environment Configuration

### Dev Environment
- **Node Strategy**: 100% Spot instances (maximum cost savings)
- **Node Counts**: min=1, desired=2, max=5
- **Best for**: Development, testing, experimentation
- **Cost**: Lowest

### Staging Environment
- **Node Strategy**: 70% Spot + 30% On-demand (realistic production testing)
- **Node Counts**: min=2, desired=3, max=8
- **Best for**: Production-like testing, staging workloads
- **Cost**: Medium

### Production Environment
- **Node Strategy**: 70% On-demand + 30% Spot (stability-focused)
- **Node Counts**: min=3, desired=5, max=10
- **Best for**: Production workloads
- **Cost**: Higher but more stable

## Quick Start

### 1. Setup S3 Backend (One-time)

```bash
# Create S3 bucket for Terraform state
aws s3api create-bucket \
  --bucket terraform-state-dev \
  --region us-east-1

aws s3api create-bucket \
  --bucket terraform-state-staging \
  --region us-east-1

aws s3api create-bucket \
  --bucket terraform-state-prod \
  --region us-east-1

# Enable versioning and encryption
for bucket in terraform-state-{dev,staging,prod}; do
  aws s3api put-bucket-versioning \
    --bucket $bucket \
    --versioning-configuration Status=Enabled

  aws s3api put-bucket-encryption \
    --bucket $bucket \
    --server-side-encryption-configuration '{
      "Rules": [{
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "aws:kms"
        }
      }]
    }'
done

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

### 2. Initialize and Deploy

```bash
# Navigate to environment directory
cd terragrunt/envs/dev/terraform

# Initialize Terragrunt (downloads modules, configures backend)
terragrunt init

# Review planned changes
terragrunt plan

# Apply configuration
terragrunt apply

# Get kubeconfig
aws eks update-kubeconfig \
  --region us-east-1 \
  --name eks-infra-dev-eks

# Verify cluster
kubectl get nodes
```

### 3. Deploy to Other Environments

```bash
# Staging
cd terragrunt/envs/staging/terraform
terragrunt init
terragrunt plan
terragrunt apply

# Production
cd terragrunt/envs/prod/terraform
terragrunt init
terragrunt plan
terragrunt apply
```

## Cluster Management

### Get Kubeconfig
```bash
aws eks update-kubeconfig \
  --region us-east-1 \
  --name eks-infra-{dev|staging|prod}-eks
```

### Scale Nodes
Edit the node group configuration in `envs/{env}/terragrunt.hcl`:
```hcl
desired_size = 5  # Change this value
```

Then apply:
```bash
cd terragrunt/envs/{env}/terraform
terragrunt apply
```

### View Logs
```bash
# Control plane logs
aws logs tail /aws/eks/eks-infra-dev-eks/cluster --follow
```

### Add Node SSH Access

The node private key is automatically generated and saved to:
```
terragrunt/modules/node-groups/eks-infra-{env}-node-key.pem
```

**Usage:**
```bash
ssh -i eks-infra-dev-node-key.pem ec2-user@<node-ip>
```

## Node Groups Details

### System Group
- **Purpose**: Runs critical cluster components (kube-system, monitoring)
- **Instance Type**: t3.medium (dev) or m5.large (prod)
- **Capacity Type**: Always ON_DEMAND (for stability)
- **Taints**: `dedicated=system:NoSchedule` (keeps app pods away)

### App Group
- **Purpose**: Runs application workloads
- **Instance Types**: t3.small, t3.medium, m5.large, c5.large (varies by env)
- **Capacity Type**: Mixed (spot in dev, on-demand in prod)
- **No taints**: Accepts all pods

### Spot Group (Prod only)
- **Purpose**: Cost optimization for fault-tolerant workloads
- **Instance Types**: m5.large, m5.xlarge, c5.large
- **Capacity Type**: SPOT (interruption possible)
- **Labels**: `capacity=spot` (use in pod specs)

## Pod Scheduling Best Practices

### Schedule on System Group
```yaml
tolerations:
  - key: dedicated
    operator: Equal
    value: system
    effect: NoSchedule
nodeSelector:
  workload: system
```

### Schedule on Spot Nodes Only
```yaml
nodeSelector:
  capacity: spot
```

### Avoid Spot Nodes
```yaml
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
      - matchExpressions:
        - key: capacity
          operator: NotIn
          values:
          - spot
```

## Cost Optimization

1. **Spot Instances**: Reduces compute costs by 70%
   - Suitable for stateless, fault-tolerant workloads
   - Use Pod Disruption Budgets for graceful handling

2. **Right-sizing**: Start with smaller instances and scale up
   - Dev: t3.small/medium (burstable, cheap)
   - Prod: m5/c5 (general-purpose, predictable)

3. **Monitoring**: Use CloudWatch to track costs
   ```bash
   # View EKS cluster costs
   aws ce get-cost-and-usage \
     --time-period Start=2024-01-01,End=2024-02-01 \
     --granularity MONTHLY \
     --metrics "UnblendedCost"
   ```

## Monitoring & Logging

### Control Plane Logs
Enabled by default, sent to CloudWatch at:
```
/aws/eks/{cluster-name}/cluster
```

Send to Datadog, New Relic, or other services as needed.

### Node Logs
SSH into nodes and check:
- `/var/log/messages` - System logs
- `/var/log/pods/` - Pod logs
- `/var/log/docker` - Docker logs

### Metrics
Use Prometheus + Grafana or CloudWatch Container Insights:
```bash
# Enable Container Insights
aws eks create-addon \
  --cluster-name eks-infra-prod-eks \
  --addon-name amazon-cloudwatch-observability
```

## Upgrading Kubernetes

1. **Update the cluster version** in `terragrunt.hcl`:
   ```hcl
   cluster_version = "1.30"
   ```

2. **Stage the update**:
   ```bash
   cd terragrunt/envs/{env}/terraform
   terragrunt plan
   ```

3. **Apply the update** (control plane first, then nodes):
   ```bash
   terragrunt apply
   ```

4. **Verify**:
   ```bash
   kubectl version --short
   ```

## Troubleshooting

### Nodes not joining cluster
```bash
# SSH into node and check bootstrap logs
ssh -i eks-infra-dev-node-key.pem ec2-user@<node-ip>
sudo tail -f /var/log/messages
```

### Pod can't reach API server
```bash
# Check security groups
aws ec2 describe-security-groups \
  --group-ids <node-sg-id>

# Check subnet routing
aws ec2 describe-route-tables \
  --subnet-ids <subnet-id>
```

### Cluster API not accessible
```bash
# Check cluster endpoint
aws eks describe-cluster \
  --name eks-infra-prod-eks \
  --query 'cluster.endpoint'
```

## Cleanup

⚠️ **WARNING**: This will delete the entire cluster and all resources.

```bash
cd terragrunt/envs/{env}/terraform

# Destroy all infrastructure
terragrunt destroy

# Remove state files (optional, if using S3)
aws s3 rm s3://terraform-state-prod \
  --region us-east-1 \
  --recursive
```

## Security Considerations

1. **Network Security**
   - Cluster API in private subnets only (production)
   - Security groups restrict traffic flow
   - VPC Flow Logs enabled for audit

2. **IAM Security**
   - Least privilege principle applied
   - IRSA enabled for pod-level IAM roles
   - No root AWS credentials in pods

3. **Encryption**
   - EBS volumes encrypted by default
   - S3 state files encrypted with KMS
   - Control plane logs encrypted

4. **Access Control**
   - Restrict API access CIDR blocks
   - Use AWS IAM for authentication
   - Enable audit logging

## Useful Commands

```bash
# View Terragrunt dependency graph
terragrunt graph-dependencies

# Destroy specific environment
cd terragrunt/envs/dev
terragrunt destroy

# Run plan across all environments
terragrunt run-all plan

# Apply across all environments (careful!)
terragrunt run-all apply

# View backend state
terragrunt state list

# View specific resource
terragrunt state show 'aws_eks_cluster.main'
```

## Files Generated by Terraform

After `terragrunt apply`, the following files are generated:

- `eks-infra-{env}-node-key.pem` - Private key for SSH access to nodes
- `backend.tf` - Auto-generated backend configuration
- `provider.tf` - Auto-generated provider configuration
- `global_variables.tf` - Auto-generated variables

Store the node key securely (e.g., AWS Secrets Manager).

## Additional Resources

- [Terragrunt Documentation](https://terragrunt.gruntwork.io/)
- [AWS EKS Best Practices](https://aws.github.io/aws-eks-best-practices/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [AWS EKS Upgrade Guide](https://docs.aws.amazon.com/eks/latest/userguide/update-cluster.html)

## Support & Contributing

For issues or improvements, follow these steps:
1. Check existing Terraform/Terragrunt logs
2. Verify AWS credentials and permissions
3. Check AWS service limits
4. Review security group and network configurations

## License

This infrastructure code is provided as-is for educational purposes.
