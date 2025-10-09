# RHEL 9 Self-Healing Lab - Deployment Guide

This comprehensive guide covers deployment across multiple platforms.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [KVM/libvirt Deployment](#kvmlibvirt-deployment)
3. [AWS Deployment](#aws-deployment)
4. [Azure Deployment](#azure-deployment)
5. [VMware vSphere Deployment](#vmware-vsphere-deployment)
6. [VirtualBox Deployment](#virtualbox-deployment)
7. [OpenStack Deployment](#openstack-deployment)
8. [Post-Deployment Validation](#post-deployment-validation)
9. [Troubleshooting](#troubleshooting)

---

## Prerequisites

### Required Software
- RHEL 9 ISO or cloud image
- SSH client
- Text editor (for configuration review)

### Network Requirements
- DHCP or static IP configuration
- Internet access (for package installation)
- Firewall rules allowing:
  - SSH (22)
  - HTTP (80)
  - HTTPS (443)
  - Cockpit (9090)
  - Node Exporter (9100)

### SSH Key
Ensure your SSH public key is configured in `configs/user-data` (line 6):
```yaml
ssh-authorized-keys:
  - ssh-rsa YOUR_PUBLIC_KEY_HERE
```

---

## KVM/libvirt Deployment

### Step 1: Install Prerequisites

```bash
# RHEL/CentOS/Fedora
sudo dnf install -y libvirt virt-install cloud-utils

# Start libvirtd
sudo systemctl enable --now libvirtd

# Add your user to libvirt group (optional)
sudo usermod -aG libvirt $USER
```

### Step 2: Download RHEL 9 ISO

```bash
# Download from Red Hat Customer Portal
# https://access.redhat.com/downloads/

# Example path
export RHEL9_ISO=/path/to/rhel-9.3-x86_64-dvd.iso
```

### Step 3: Deploy Using Script

```bash
cd scripts/
chmod +x deploy-locally-sample.sh
./deploy-locally-sample.sh
```

### Step 4: Monitor Deployment

```bash
# Watch VM console
virsh console rhel9-selfheal

# Check VM status
virsh list --all

# Get IP address
virsh domifaddr rhel9-selfheal
```

### Manual virt-install Command

```bash
virt-install \
  --name rhel9-selfheal \
  --memory 4096 \
  --vcpus 2 \
  --disk size=20 \
  --os-variant rhel9.0 \
  --cdrom $RHEL9_ISO \
  --cloud-init user-data=./configs/user-data,meta-data=./configs/meta-data \
  --network network=default \
  --graphics none \
  --console pty,target_type=serial \
  --wait 0
```

---

## AWS Deployment

### Step 1: Launch EC2 Instance

```bash
# Using AWS CLI
aws ec2 run-instances \
  --image-id ami-XXXXXXXXX \
  --instance-type t3.medium \
  --key-name your-key-pair \
  --security-group-ids sg-XXXXXXXXX \
  --subnet-id subnet-XXXXXXXXX \
  --user-data file://configs/user-data \
  --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=rhel9-selfheal}]'
```

### Step 2: Configure Security Group

Allow inbound traffic:
- SSH (22) - Your IP
- HTTP (80) - 0.0.0.0/0
- HTTPS (443) - 0.0.0.0/0
- Cockpit (9090) - Your IP
- Node Exporter (9100) - Prometheus server

### Step 3: Access Instance

```bash
# Get public IP
aws ec2 describe-instances \
  --filters "Name=tag:Name,Values=rhel9-selfheal" \
  --query 'Reservations[*].Instances[*].PublicIpAddress'

# SSH to instance
ssh admin@<public-ip>
```

### Using AWS Console

1. Navigate to EC2 Dashboard
2. Click "Launch Instance"
3. Select RHEL 9 AMI
4. Choose instance type: t3.medium or larger
5. Configure network settings
6. In "Advanced Details" → "User data", paste contents of `configs/user-data`
7. Add tags (Name: rhel9-selfheal)
8. Configure security group as above
9. Launch instance

---

## Azure Deployment

### Step 1: Create Resource Group

```bash
az group create \
  --name rhel9-selfheal-rg \
  --location eastus
```

### Step 2: Deploy VM

```bash
# Create VM with cloud-init
az vm create \
  --resource-group rhel9-selfheal-rg \
  --name rhel9-selfheal \
  --image RedHat:RHEL:9_3:latest \
  --size Standard_B2s \
  --admin-username admin \
  --ssh-key-value ~/.ssh/id_rsa.pub \
  --custom-data configs/user-data
```

### Step 3: Configure NSG

```bash
# Allow HTTP
az vm open-port --resource-group rhel9-selfheal-rg --name rhel9-selfheal --port 80

# Allow HTTPS
az vm open-port --resource-group rhel9-selfheal-rg --name rhel9-selfheal --port 443

# Allow Cockpit
az vm open-port --resource-group rhel9-selfheal-rg --name rhel9-selfheal --port 9090

# Allow Node Exporter
az vm open-port --resource-group rhel9-selfheal-rg --name rhel9-selfheal --port 9100
```

### Step 4: Get IP and Connect

```bash
az vm show -d \
  --resource-group rhel9-selfheal-rg \
  --name rhel9-selfheal \
  --query publicIps -o tsv

ssh admin@<public-ip>
```

---

## VMware vSphere Deployment

### Step 1: Prepare Cloud-Init ISO

```bash
# Install cloud-utils
sudo dnf install -y cloud-utils

# Create ISO
cd configs/
cloud-localds config.iso user-data meta-data

# Transfer to vSphere datastore
```

### Step 2: Create VM in vSphere

1. Upload RHEL 9 ISO to datastore
2. Create new VM:
   - Guest OS: Red Hat Enterprise Linux 9 (64-bit)
   - CPU: 2 cores
   - Memory: 4 GB
   - Disk: 20 GB
   - Network: VM Network
3. Attach RHEL 9 ISO to CD/DVD drive 1
4. Attach config.iso to CD/DVD drive 2
5. Power on VM

### Step 3: Monitor via Console

- Open VM console in vSphere
- Watch cloud-init progress
- Check `/var/log/cloud-init.log`

---

## VirtualBox Deployment

### Step 1: Create Cloud-Init ISO

```bash
cd configs/
cloud-localds config.iso user-data meta-data
```

### Step 2: Create VM

```bash
# Using VBoxManage
VBoxManage createvm --name rhel9-selfheal --ostype RedHat_64 --register

VBoxManage modifyvm rhel9-selfheal \
  --memory 4096 \
  --cpus 2 \
  --nic1 nat \
  --natpf1 "ssh,tcp,,2222,,22" \
  --natpf1 "http,tcp,,8080,,80" \
  --natpf1 "cockpit,tcp,,9090,,9090"

VBoxManage createhd --filename ~/VirtualBox\ VMs/rhel9-selfheal/rhel9-selfheal.vdi --size 20480

VBoxManage storagectl rhel9-selfheal --name "SATA Controller" --add sata --controller IntelAhci

VBoxManage storageattach rhel9-selfheal \
  --storagectl "SATA Controller" \
  --port 0 \
  --device 0 \
  --type hdd \
  --medium ~/VirtualBox\ VMs/rhel9-selfheal/rhel9-selfheal.vdi

VBoxManage storagectl rhel9-selfheal --name "IDE Controller" --add ide

VBoxManage storageattach rhel9-selfheal \
  --storagectl "IDE Controller" \
  --port 0 \
  --device 0 \
  --type dvddrive \
  --medium /path/to/rhel-9.iso

VBoxManage storageattach rhel9-selfheal \
  --storagectl "IDE Controller" \
  --port 1 \
  --device 0 \
  --type dvddrive \
  --medium config.iso

# Start VM
VBoxManage startvm rhel9-selfheal --type headless
```

### Step 3: Access via Port Forwarding

```bash
ssh -p 2222 admin@localhost
curl http://localhost:8080/health
```

---

## OpenStack Deployment

### Step 1: Upload Image

```bash
# Upload RHEL 9 cloud image
openstack image create "RHEL-9" \
  --file rhel-9-x86_64-kvm.qcow2 \
  --disk-format qcow2 \
  --container-format bare \
  --public
```

### Step 2: Launch Instance

```bash
openstack server create \
  --image RHEL-9 \
  --flavor m1.medium \
  --key-name your-keypair \
  --security-group default \
  --security-group web \
  --user-data configs/user-data \
  rhel9-selfheal
```

### Step 3: Assign Floating IP

```bash
# Create floating IP
openstack floating ip create public

# Assign to instance
openstack server add floating ip rhel9-selfheal <floating-ip>
```

### Step 4: Configure Security Groups

```bash
openstack security group rule create default \
  --protocol tcp --dst-port 80 --remote-ip 0.0.0.0/0

openstack security group rule create default \
  --protocol tcp --dst-port 443 --remote-ip 0.0.0.0/0

openstack security group rule create default \
  --protocol tcp --dst-port 9090 --remote-ip 0.0.0.0/0

openstack security group rule create default \
  --protocol tcp --dst-port 9100 --remote-ip 0.0.0.0/0
```

---

## Post-Deployment Validation

### Wait for Deployment to Complete

Cloud-init typically takes 5-10 minutes to complete. Monitor progress:

```bash
# SSH to instance
ssh admin@<instance-ip>

# Check cloud-init status
cloud-init status --wait

# Review setup log
sudo tail -f /var/log/selfheal-setup.log
```

### Validate Services

```bash
# Check service status
systemctl is-active nginx docker keepalived firewalld fail2ban

# Check health endpoint
curl http://localhost/health

# Verify node_exporter
curl http://localhost:9100/metrics | head -20

# Check deployment status
cat /etc/selfheal-status
```

### Test Self-Healing

```bash
# Stop a service
sudo systemctl stop nginx

# Wait 60 seconds for health monitor to run
sleep 60

# Check recovery log
sudo tail /var/log/selfheal-recovery.log

# Verify service is back up
systemctl is-active nginx
```

### Access Web Interfaces

- **NGINX Health**: `http://<instance-ip>/health`
- **Cockpit**: `https://<instance-ip>:9090`
- **Node Exporter**: `http://<instance-ip>:9100/metrics`

---

## Troubleshooting

### Cloud-init Fails

```bash
# Check cloud-init logs
sudo cat /var/log/cloud-init.log
sudo cat /var/log/cloud-init-output.log

# Re-run cloud-init (dangerous!)
sudo cloud-init clean --logs
sudo cloud-init init
```

### Services Not Starting

```bash
# Check service status
sudo systemctl status nginx
sudo systemctl status docker
sudo systemctl status keepalived

# View service logs
sudo journalctl -u nginx -n 50
sudo journalctl -u docker -n 50

# Check SELinux denials
sudo ausearch -m avc -ts recent
```

### Network Issues

```bash
# Check interface
ip addr show

# Check routes
ip route show

# Test connectivity
ping -c 4 8.8.8.8

# Check firewall
sudo firewall-cmd --list-all
```

### Node Exporter Not Working

```bash
# Check service
sudo systemctl status node_exporter

# Check binary
ls -l /usr/local/bin/node_exporter

# Check firewall
sudo firewall-cmd --list-ports | grep 9100

# Test locally
curl http://localhost:9100/metrics
```

### Keepalived Issues

```bash
# Check configuration
sudo cat /etc/keepalived/keepalived.conf

# Check detected interface
ip addr show

# View keepalived logs
sudo journalctl -u keepalived -f
```

---

## Cleanup

### KVM/libvirt

```bash
virsh destroy rhel9-selfheal
virsh undefine rhel9-selfheal --remove-all-storage
```

### AWS

```bash
aws ec2 terminate-instances --instance-ids <instance-id>
```

### Azure

```bash
az group delete --name rhel9-selfheal-rg --yes
```

### VirtualBox

```bash
VBoxManage controlvm rhel9-selfheal poweroff
VBoxManage unregistervm rhel9-selfheal --delete
```

### OpenStack

```bash
openstack server delete rhel9-selfheal
```

---

## Next Steps

- [Configure Prometheus](https://prometheus.io/docs/prometheus/latest/configuration/configuration/)
- [Set up Grafana dashboards](https://grafana.com/docs/grafana/latest/)
- [Implement log aggregation](https://www.elastic.co/guide/en/beats/filebeat/current/index.html)
- [Scale horizontally with load balancer](https://docs.nginx.com/nginx/admin-guide/load-balancer/http-load-balancer/)

---

**For additional help, see [ARCHITECTURE.md](ARCHITECTURE.md) and [TROUBLESHOOTING.md](TROUBLESHOOTING.md)**
