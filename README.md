# 🚀 RHEL 9 Self-Healing Lab — Enterprise-Grade Infrastructure

## ✅ Features

- **15+ Services Auto-Configured**: NGINX, Docker, firewalld, keepalived, fail2ban, unbound, node_exporter, etc.
- **100% Automated Deployment**: Via cloud-init + embedded Bash script
- **Self-Healing Architecture**: Cron-based monitor auto-restarts failed services every minute
- **Production-Ready Monitoring**: Node Exporter (port 9100) for Prometheus integration
- **Smart Network Detection**: Auto-detects primary network interface and subnet for keepalived
- **Robust Error Handling**: All operations logged with timestamps and error checking
- **99.99% Uptime Simulation**: Background failure injector for testing self-healing

---

## 🔧 What's Fixed

✅ Dynamic network interface detection (no hardcoded eth0)  
✅ Proper node_exporter installation (no wildcard issues)  
✅ Dynamic timestamps in all logs  
✅ Comprehensive error handling throughout setup  
✅ Intelligent deployment script with validation  
✅ Automatic status file generation (`/etc/selfheal-status`)  
✅ Removed unconditional reboot for safer deployment

---

## 📁 Contents

- `configs/user-data` → Cloud-init configuration + complete setup script
- `configs/meta-data` → Instance hostname & ID
- `scripts/deploy-locally-sample.sh` → Production-ready KVM/libvirt deployment script

---

## 🛠️ How to Deploy

### KVM / libvirt (Recommended)

Use the enhanced deployment script:

```bash
# Set your RHEL9 ISO path
export RHEL9_ISO=/path/to/rhel-9.x-x86_64-dvd.iso

# Run deployment script
cd scripts/
chmod +x deploy-locally-sample.sh
./deploy-locally-sample.sh
```

The script includes:

- ✅ Prerequisites validation
- ✅ libvirtd service check
- ✅ File existence verification
- ✅ VM conflict detection
- ✅ Colorized output for easy monitoring

### AWS / OpenStack / Azure

Paste contents of `configs/user-data` into the instance User Data field during VM creation.

### VMware / VirtualBox

Generate config-drive ISO:

```bash
sudo dnf install -y cloud-utils
cd configs/
cloud-localds config.iso user-data meta-data
```

Then attach `config.iso` to your VM as a CD-ROM.

---

## 🔐 SSH Access

Default user: `admin` (sudo-enabled, no password required)

```bash
ssh admin@<instance-ip>
```

The SSH public key is pre-configured in `configs/user-data`.

---

## 📈 Validation & Monitoring

### After Boot (wait 5-10 minutes for full deployment)

```bash
# Check NGINX health endpoint
curl http://<instance-ip>/health

# Verify core services
ssh admin@<instance-ip> 'systemctl is-active nginx docker keepalived firewalld'

# Review deployment logs
ssh admin@<instance-ip> 'tail -100 /var/log/selfheal-setup.log'

# Check deployment status
ssh admin@<instance-ip> 'cat /etc/selfheal-status'
```

### Monitor Self-Healing

```bash
# Watch recovery log
ssh admin@<instance-ip> 'tail -f /var/log/selfheal-recovery.log'

# View uptime simulator (failure injection)
ssh admin@<instance-ip> 'tail -f /var/log/uptime-simulator.log'
```

### Prometheus Metrics

Node Exporter is available at: `http://<instance-ip>:9100/metrics`

---

## 📊 Deployed Services

| Service | Port | Purpose |
|---------|------|---------|
| NGINX | 80, 443 | Web server with /health endpoint |
| Docker | - | Container runtime |
| Keepalived | - | VRRP/HA with auto-detected VIP |
| Firewalld | - | Firewall management |
| Fail2ban | - | Intrusion prevention |
| Unbound | 53 | DNS resolver |
| Cockpit | 9090 | Web-based admin interface |
| Node Exporter | 9100 | Prometheus metrics |
| Chrony | 123 | NTP time sync |
| Postfix | 25 | Mail transfer agent |

---

## 🔍 Troubleshooting

### Check deployment status

```bash
cat /etc/selfheal-status
```

### View all logs

```bash
ls -lh /var/log/selfheal*.log
```

### Manual service restart

```bash
sudo systemctl restart nginx docker keepalived
```

### Verify network configuration

```bash
ip addr show
cat /etc/keepalived/keepalived.conf
```

---

## 🏗️ Architecture

- **Base OS**: RHEL 9 (SELinux enforcing)
- **Init System**: systemd
- **Package Manager**: dnf
- **Cloud Init**: Automated provisioning
- **Self-Healing**: Cron-based (1-minute intervals)
- **Monitoring**: Node Exporter + custom health checks
- **Security**: fail2ban, SSH hardening, auditd

---

📦 **Generated**: 2025-09-18 10:51:42  
🔧 **Enhanced**: Production-ready with comprehensive fixes  
📝 **License**: Use freely for learning and production environments

---
