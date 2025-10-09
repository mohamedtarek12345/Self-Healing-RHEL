# Quick Start Guide

Get up and running with RHEL 9 Self-Healing Lab in 5 minutes.

---

## Prerequisites

- RHEL 9 ISO or access to cloud provider
- SSH key pair
- 4GB RAM, 2 vCPUs, 20GB disk

---

## Step 1: Configure SSH Key

Edit `configs/user-data` line 6:

```bash
# Replace with your public key
ssh-rsa AAAAB3Nza... your-key-here
```

---

## Step 2: Deploy

### KVM/libvirt (Linux)

```bash
export RHEL9_ISO=/path/to/rhel-9.iso
cd scripts/
chmod +x deploy-locally-sample.sh
./deploy-locally-sample.sh
```

### AWS

```bash
# Launch EC2 instance, paste configs/user-data in User Data field
# Wait 5-10 minutes for deployment
```

### Azure

```bash
az vm create \
  --resource-group mygroup \
  --name rhel9-selfheal \
  --image RedHat:RHEL:9_3:latest \
  --size Standard_B2s \
  --custom-data configs/user-data
```

---

## Step 3: Validate

Wait 5-10 minutes, then:

```bash
# Get IP address (varies by platform)
IP=<your-instance-ip>

# Test health endpoint
curl http://$IP/health

# SSH to instance
ssh admin@$IP

# Check deployment status
cat /etc/selfheal-status

# Validate all components
cd scripts/
chmod +x validate-deployment.sh
./validate-deployment.sh $IP
```

---

## Step 4: Test Self-Healing

```bash
# Run self-healing test
cd scripts/
chmod +x test-selfhealing.sh
./test-selfhealing.sh $IP nginx
```

---

## Step 5: Monitor

### Access Web Interfaces

- **Health Check**: http://$IP/health
- **Cockpit**: https://$IP:9090
- **Metrics**: http://$IP:9100/metrics

### View Logs

```bash
ssh admin@$IP
sudo tail -f /var/log/selfheal-recovery.log
```

---

## Common Issues

**Services not starting?**

```bash
ssh admin@$IP 'sudo systemctl status nginx docker'
```

**Cloud-init still running?**

```bash
ssh admin@$IP 'cloud-init status --wait'
```

**Check logs:**

```bash
ssh admin@$IP 'sudo cat /var/log/selfheal-setup.log'
```

---

## Next Steps

- [Full Deployment Guide](DEPLOYMENT_GUIDE.md)
- [Architecture Overview](ARCHITECTURE.md)
- [Prometheus Integration](PROMETHEUS_INTEGRATION.md)
- [Troubleshooting](TROUBLESHOOTING.md)

---

**Need help?** See [TROUBLESHOOTING.md](TROUBLESHOOTING.md) or open an issue.
