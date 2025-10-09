# RHEL 9 Self-Healing Lab - Troubleshooting Guide

Common issues and their solutions.

---

## Deployment Issues

### Cloud-init Not Running

**Symptoms:** Services not configured, setup script not executed

**Diagnosis:**

```bash
sudo cloud-init status
cat /var/log/cloud-init.log
```

**Solution:**

```bash
# Re-run setup manually
sudo /var/lib/cloud/scripts/per-instance/rhel9-selfheal-setup.sh
```

### Package Installation Fails

**Symptoms:** dnf errors in logs

**Solution:**

```bash
# Check subscription
sudo subscription-manager status
sudo subscription-manager attach --auto
```

---

## Service Issues

### NGINX Won't Start

**Diagnosis:**

```bash
sudo systemctl status nginx
sudo nginx -t
```

**Common Fixes:**

- Port 80 already in use: `sudo lsof -i :80`
- SELinux blocking: `sudo ausearch -m avc -c nginx`
- Config syntax error: Check `/etc/nginx/conf.d/`

### Docker Fails to Start

**Diagnosis:**

```bash
sudo systemctl status docker
sudo journalctl -u docker -n 50
```

**Solutions:**

- Check cgroups v2 compatibility
- Verify storage driver: `docker info`
- Check disk space: `df -h /var/lib/docker`

### Keepalived Not Running

**Diagnosis:**

```bash
sudo systemctl status keepalived
cat /etc/keepalived/keepalived.conf
```

**Common Issues:**

- Wrong interface: Check auto-detected interface
- No VRRP peer: This is expected for single instance
- IP conflict: Verify virtual IP isn't in use

---

## Network Issues

### Can't Access Services

**Check firewall:**

```bash
sudo firewall-cmd --list-all
sudo firewall-cmd --add-service=http --permanent
sudo firewall-cmd --reload
```

### No Internet Connectivity

**Diagnosis:**

```bash
ping -c 4 8.8.8.8
ip route show
```

**Solution:**

```bash
# Check default gateway
ip route add default via <gateway-ip>
```

---

## Self-Healing Issues

### Health Monitor Not Running

**Check cron:**

```bash
crontab -l
sudo systemctl status crond
```

**Verify script:**

```bash
ls -l /usr/local/bin/health-monitor.sh
sudo /usr/local/bin/health-monitor.sh
```

### Services Not Auto-Recovering

**Check logs:**

```bash
sudo tail -f /var/log/selfheal-recovery.log
```

**Manual trigger:**

```bash
sudo /usr/local/bin/health-monitor.sh
```

---

## Monitoring Issues

### Node Exporter Not Accessible

**Check service:**

```bash
sudo systemctl status node_exporter
curl http://localhost:9100/metrics
```

**Check firewall:**

```bash
sudo firewall-cmd --add-port=9100/tcp --permanent
sudo firewall-cmd --reload
```

---

## Quick Diagnostic Commands

```bash
# System status
cat /etc/selfheal-status

# All logs
sudo ls -lh /var/log/selfheal*.log

# All services
systemctl is-active nginx docker keepalived firewalld

# Network
ip addr show
sudo firewall-cmd --list-all

# Disk space
df -h

# Memory
free -h
```

---

For detailed architecture information, see [ARCHITECTURE.md](ARCHITECTURE.md)
