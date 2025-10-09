# Frequently Asked Questions (FAQ)

Common questions about the RHEL 9 Self-Healing Lab.

---

## General Questions

### What is this project?

An automated, production-ready RHEL 9 infrastructure setup with self-healing capabilities. It deploys 15+ services and automatically recovers from failures.

### What makes it "self-healing"?

A cron job runs every minute checking critical services (nginx, docker, keepalived, firewalld). If any service is down, it automatically restarts it and logs the recovery.

### Is this production-ready?

Yes, with proper security hardening. Review [SECURITY.md](../SECURITY.md) before production deployment.

### What's the licensing?

MIT License - free to use, modify, and distribute. See [LICENSE](../LICENSE).

---

## Deployment Questions

### Which platforms are supported?

- KVM/libvirt
- AWS EC2
- Azure VMs
- VMware vSphere
- VirtualBox
- OpenStack
- Any cloud-init compatible platform

### How long does deployment take?

- Initial boot: 2-5 minutes
- Package installation: 3-7 minutes
- Configuration: 1-2 minutes
- **Total: 5-15 minutes** depending on network speed

### Can I deploy without internet access?

Partial. You need internet for:

- Package installation (dnf)
- Node Exporter download
- RHEL subscription (if required)

You can pre-stage packages for offline deployment.

### Do I need a RHEL subscription?

For RHEL systems, yes. Alternatively, use:

- RHEL Developer Subscription (free)
- CentOS Stream 9
- Rocky Linux 9
- AlmaLinux 9

---

## Configuration Questions

### How do I change the SSH key?

Edit `configs/user-data` line 6:

```yaml
ssh-authorized-keys:
  - ssh-rsa YOUR_PUBLIC_KEY_HERE
```

### Can I add more services?

Yes! Edit the `runcmd` section in `configs/user-data` to add packages and configuration.

### How do I change which services are monitored?

Edit the `SERVICES` array in the health monitor script (line 183 in user-data):

```bash
SERVICES=("nginx" "docker" "keepalived" "firewalld" "your-service")
```

### Can I disable the uptime simulator?

Yes. Comment out or remove lines 202-221 in `configs/user-data`.

### How do I change the virtual IP?

The virtual IP is auto-detected based on your subnet. To override, edit the keepalived configuration section (lines 102-139 in user-data).

---

## Technical Questions

### Why does keepalived show as failed?

Keepalived requires a VRRP peer to function properly. On a single instance without a peer, it's expected to show warnings. The service is configured correctly.

### What's the difference between docker and podman?

Both are installed:

- **Docker**: Traditional container runtime with daemon
- **Podman**: Daemonless, rootless-capable alternative

Use whichever fits your workflow.

### How is the network interface detected?

Using this command:

```bash
ip route | grep default | awk '{print $5}' | head -n1
```

### What's the overhead of self-healing?

Minimal. The health monitor runs for ~1 second every minute, using negligible CPU/memory.

### Can I run multiple instances?

Yes! For HA setup:

1. Deploy multiple instances with same user-data
2. Adjust keepalived priority (100, 90, 80, etc.)
3. Configure load balancer

---

## Monitoring Questions

### How do I integrate with Prometheus?

See [PROMETHEUS_INTEGRATION.md](PROMETHEUS_INTEGRATION.md) for complete guide.

Quick config:

```yaml
scrape_configs:
  - job_name: 'rhel9-selfheal'
    static_configs:
      - targets: ['<instance-ip>:9100']
```

### What metrics are available?

Node Exporter provides 100+ metrics including:

- CPU usage
- Memory usage
- Disk I/O
- Network traffic
- Process statistics

Full list: <http://instance-ip:9100/metrics>

### Can I add custom metrics?

Yes! Create custom metrics via Node Exporter textfile collector. See [PROMETHEUS_INTEGRATION.md](PROMETHEUS_INTEGRATION.md).

### How do I view logs centrally?

Configure rsyslog to forward to central server:

```bash
# Add to /etc/rsyslog.conf
*.* @your-log-server:514
```

---

## Security Questions

### Is SSH password authentication disabled?

Yes. Only SSH key authentication is allowed.

### Is root login disabled?

Yes. Root login via SSH is disabled. Use `admin` user with sudo.

### What firewall rules are applied?

- **Allowed**: SSH (22), HTTP (80), HTTPS (443), Cockpit (9090), Node Exporter (9100)
- **Default**: Deny all other inbound traffic

### Is SELinux enabled?

Yes, in Enforcing mode by default.

### Should I change default passwords?

Yes! Change the keepalived authentication password in user-data before deployment:

```bash
auth_pass secretpass  # Change this!
```

### How do I harden this further?

See [SECURITY.md](../SECURITY.md) for comprehensive security recommendations.

---

## Troubleshooting Questions

### Services aren't starting. What do I check?

1. Check cloud-init status: `cloud-init status`
2. Review setup log: `cat /var/log/selfheal-setup.log`
3. Check service logs: `journalctl -u nginx`
4. Verify SELinux: `ausearch -m avc -ts recent`

### Self-healing isn't working. Why?

Check:

1. Cron service: `systemctl status crond`
2. Cron job exists: `crontab -l`
3. Script is executable: `ls -l /usr/local/bin/health-monitor.sh`
4. Run manually: `sudo /usr/local/bin/health-monitor.sh`

### How do I get support?

1. Check [TROUBLESHOOTING.md](TROUBLESHOOTING.md)
2. Search existing GitHub issues
3. Open new issue with:
   - Platform details
   - Error logs
   - Steps to reproduce

### Can I see a demo?

Deploy to a local VM using the quick start guide. Full deployment takes ~10 minutes.

---

## Performance Questions

### What are the minimum requirements?

- **CPU**: 2 cores
- **RAM**: 4 GB
- **Disk**: 20 GB
- **Network**: Internet access for initial setup

### Can I run this on smaller instances?

Possible but not recommended. Minimum:

- 1 vCPU, 2GB RAM (will be slow)
- Some services may need tuning

### How do I optimize performance?

1. Adjust tuned profile
2. Tune nginx worker processes
3. Optimize Docker logging
4. Review kernel parameters

See [ARCHITECTURE.md](ARCHITECTURE.md) for details.

---

## Contribution Questions

### How can I contribute?

See [CONTRIBUTING.md](../CONTRIBUTING.md) for guidelines.

### What contributions are needed?

- Additional cloud platform support
- Terraform/Ansible automation
- Documentation improvements
- Bug fixes and enhancements

### How do I report bugs?

Open an issue on GitHub with:

- Description
- Steps to reproduce
- Expected vs actual behavior
- Environment details

---

## Miscellaneous

### Why RHEL 9?

- Enterprise-grade stability
- Long support lifecycle
- SELinux integration
- Industry standard

### Will this work on CentOS/Rocky/Alma?

Yes! Minor adjustments may be needed for package names or repositories.

### Can I use this for learning?

Absolutely! This is an excellent learning project for:

- Linux system administration
- Cloud-init automation
- Self-healing architectures
- Infrastructure monitoring

### Is there a video tutorial?

Not yet, but contributions welcome!

### Where can I learn more?

- [Architecture Documentation](ARCHITECTURE.md)
- [Deployment Guide](DEPLOYMENT_GUIDE.md)
- [RHEL 9 Documentation](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9)

---

**Question not answered?** Open an issue with the `question` label.
