# Security Policy

## Supported Versions

| Version | Supported          |
| ------- | ------------------ |
| 2.x     | :white_check_mark: |
| 1.x     | :x:                |

---

## Security Features

### Built-in Security

- **SELinux**: Enforcing mode enabled by default
- **Firewalld**: Only required ports opened
- **Fail2ban**: SSH brute force protection
- **SSH Hardening**: Root login disabled, key-based auth only
- **Auditd**: System call auditing enabled
- **Minimal Services**: Only required services running

### Network Security

- Default deny firewall policy
- Port restrictions:
  - 22 (SSH) - Restricted to admin access
  - 80/443 (HTTP/HTTPS) - Public web services
  - 9090 (Cockpit) - Should be restricted to admin network
  - 9100 (Node Exporter) - Should be restricted to Prometheus server

---

## Security Recommendations

### Before Deployment

1. **Replace SSH Key**: Update the SSH public key in `configs/user-data` (line 6)

   ```yaml
   ssh-authorized-keys:
     - ssh-rsa YOUR_PUBLIC_KEY_HERE
   ```

2. **Change Keepalived Password**: Modify auth password in setup script

   ```bash
   auth_pass secretpass  # Change this!
   ```

3. **Review Firewall Rules**: Adjust based on your network requirements

### After Deployment

1. **Subscribe to Security Updates**

   ```bash
   sudo dnf install -y dnf-automatic
   sudo systemctl enable --now dnf-automatic.timer
   ```

2. **Configure Fail2ban**

   ```bash
   # Review and adjust ban times
   sudo vim /etc/fail2ban/jail.local
   ```

3. **Restrict Cockpit Access**

   ```bash
   sudo firewall-cmd --remove-service=cockpit --permanent
   sudo firewall-cmd --add-rich-rule='rule family="ipv4" source address="YOUR_ADMIN_IP" service name="cockpit" accept' --permanent
   sudo firewall-cmd --reload
   ```

4. **Restrict Node Exporter**

   ```bash
   sudo firewall-cmd --remove-port=9100/tcp --permanent
   sudo firewall-cmd --add-rich-rule='rule family="ipv4" source address="PROMETHEUS_IP" port port="9100" protocol="tcp" accept' --permanent
   sudo firewall-cmd --reload
   ```

5. **Enable Automatic Security Updates**

   ```bash
   sudo systemctl enable --now dnf-automatic-install.timer
   ```

---

## Known Security Considerations

### Admin User Passwordless Sudo

The `admin` user has passwordless sudo for automation purposes. In production:

1. **Option A**: Remove passwordless sudo after initial setup

   ```bash
   sudo visudo
   # Change: admin ALL=(ALL) NOPASSWD:ALL
   # To: admin ALL=(ALL) ALL
   ```

2. **Option B**: Use a dedicated automation user with limited privileges

### Virtual IP Conflict

Keepalived assigns a virtual IP that could conflict with existing IPs. Review the detected subnet before deployment.

### Unbound DNS

Unbound is configured for localhost only. If exposing to network, implement proper access controls.

---

## Reporting a Vulnerability

### Please DO NOT open public issues for security vulnerabilities

Instead:

1. **Email**: Send details to <security@example.com> (replace with actual contact)
2. **Include**:
   - Description of the vulnerability
   - Steps to reproduce
   - Potential impact
   - Suggested fix (if any)

### Response Timeline

- **Initial Response**: Within 48 hours
- **Assessment**: Within 5 business days
- **Fix Timeline**: Depends on severity
  - Critical: 7 days
  - High: 14 days
  - Medium: 30 days
  - Low: 90 days

### What to Expect

1. Acknowledgment of your report
2. Assessment of the vulnerability
3. Development of a fix
4. Coordinated disclosure
5. Credit in security advisory (if desired)

---

## Security Best Practices

### Production Deployments

1. **Network Segmentation**: Deploy in isolated network segments
2. **Least Privilege**: Remove unnecessary services and permissions
3. **Regular Updates**: Keep system and packages updated
4. **Log Monitoring**: Forward logs to SIEM
5. **Backup**: Regular backups of critical data
6. **Incident Response**: Have a plan for security incidents

### Compliance

For compliance requirements (PCI DSS, HIPAA, etc.):

- Review and adjust SELinux policies
- Implement additional audit rules
- Configure centralized logging
- Implement intrusion detection (IDS)
- Regular vulnerability scanning

---

## Security Checklist

- [ ] Changed default SSH key
- [ ] Changed keepalived password
- [ ] Restricted Cockpit access to admin network
- [ ] Restricted Node Exporter to Prometheus server
- [ ] Enabled automatic security updates
- [ ] Configured log forwarding
- [ ] Reviewed and adjusted firewall rules
- [ ] Disabled passwordless sudo (if not needed)
- [ ] Implemented backup strategy
- [ ] Documented security procedures

---

## Additional Resources

- [RHEL 9 Security Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/security_hardening/index)
- [SELinux User's Guide](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9/html/using_selinux/index)
- [CIS RHEL 9 Benchmark](https://www.cisecurity.org/benchmark/red_hat_linux)

---

**Last Updated**: 2025-10-09
