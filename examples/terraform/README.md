# Terraform Deployment for RHEL 9 Self-Healing Lab

Deploy the RHEL 9 Self-Healing Lab to AWS using Terraform.

---

## Prerequisites

- Terraform >= 1.0
- AWS CLI configured with credentials
- AWS SSH key pair created

---

## Usage

### 1. Initialize Terraform

```bash
cd examples/terraform/
terraform init
```

### 2. Configure Variables

Create `terraform.tfvars`:

```hcl
aws_region       = "us-east-1"
instance_type    = "t3.medium"
key_name         = "your-key-pair-name"
environment      = "lab"
use_elastic_ip   = false

# Restrict SSH access to your IP
allowed_ssh_cidr = ["YOUR_IP/32"]

# Restrict metrics access to Prometheus server
prometheus_cidr  = ["PROMETHEUS_IP/32"]
```

### 3. Update SSH Key

Before deployment, update the SSH key in `../../configs/user-data`:

```yaml
ssh-authorized-keys:
  - ssh-rsa YOUR_PUBLIC_KEY_HERE
```

### 4. Plan Deployment

```bash
terraform plan
```

### 5. Deploy

```bash
terraform apply
```

### 6. Get Outputs

```bash
# Get instance details
terraform output

# SSH to instance
terraform output -raw ssh_command | sh

# Check health endpoint
curl $(terraform output -raw health_url)
```

---

## Validation

Wait 5-10 minutes for deployment, then:

```bash
# SSH to instance
ssh admin@$(terraform output -raw public_ip)

# Check deployment status
cat /etc/selfheal-status

# Validate services
systemctl is-active nginx docker keepalived firewalld
```

---

## Cleanup

```bash
terraform destroy
```

---

## Advanced Configuration

### Multiple Instances

Create multiple instances for HA:

```hcl
# In main.tf
resource "aws_instance" "rhel9_selfheal" {
  count = 3
  # ... rest of configuration
}
```

### Custom VPC

Add VPC configuration:

```hcl
resource "aws_vpc" "main" {
  cidr_block = "10.0.0.0/16"
}
```

### Auto Scaling Group

Convert to launch template for ASG:

```hcl
resource "aws_launch_template" "rhel9_selfheal" {
  # ... configuration
}

resource "aws_autoscaling_group" "rhel9_selfheal" {
  # ... configuration
}
```

---

## Cost Estimation

Estimated monthly cost (us-east-1):
- t3.medium: ~$30/month
- 20GB gp3: ~$2/month
- Data transfer: Varies
- **Total: ~$35/month**

Use `terraform cost` or AWS Cost Calculator for accurate estimates.

---

## Troubleshooting

**Instance fails to deploy:**
```bash
# Check Terraform state
terraform show

# View AWS console for errors
aws ec2 describe-instances --instance-ids $(terraform output -raw instance_id)
```

**Can't SSH:**
```bash
# Verify security group
aws ec2 describe-security-groups --group-ids $(terraform output security_group_id)

# Check instance status
aws ec2 describe-instance-status --instance-ids $(terraform output -raw instance_id)
```

---

For more details, see the [main documentation](../../README.md).
