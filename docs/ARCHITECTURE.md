# RHEL 9 Self-Healing Lab - Architecture

## Overview

This lab implements a production-ready, self-healing infrastructure platform on RHEL 9 using cloud-init for automated provisioning and systemd for service management.

---

## System Architecture

```bash
┌─────────────────────────────────────────────────────────────┐
│                    RHEL 9 Base System                       │
│                   (SELinux Enforcing)                       │
└─────────────────────────────────────────────────────────────┘
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
        ▼                     ▼                     ▼
┌──────────────┐    ┌──────────────┐      ┌──────────────┐
│  Web Layer   │    │ Monitoring   │      │  Security    │
│              │    │              │      │              │
│ • NGINX      │    │ • Node       │      │ • Firewalld  │
│ • Cockpit    │    │   Exporter   │      │ • Fail2ban   │
│              │    │ • Rsyslog    │      │ • Auditd     │
└──────────────┘    └──────────────┘      └──────────────┘
        │                     │                     │
        └─────────────────────┼─────────────────────┘
                              │
                              ▼
                  ┌──────────────────────┐
                  │  Self-Healing Core   │
                  │                      │
                  │ • health-monitor.sh  │
                  │ • Cron (1min)        │
                  │ • Auto-restart       │
                  └──────────────────────┘
                              │
        ┌─────────────────────┼─────────────────────┐
        │                     │                     │
        ▼                     ▼                     ▼
┌──────────────┐    ┌──────────────┐      ┌──────────────┐
│ Container    │    │   Network    │      │  Support     │
│              │    │              │      │              │
│ • Docker     │    │ • Keepalived │      │ • Chrony     │
│ • Podman     │    │ • Unbound    │      │ • Postfix    │
│              │    │              │      │ • Tuned      │
└──────────────┘    └──────────────┘      └──────────────┘
```

---

## Component Details

### 1. Web Layer

#### NGINX (Port 80, 443)

- **Purpose**: Reverse proxy and web server
- **Health Endpoint**: `/health` returns HTTP 200 "OK"
- **Configuration**: `/etc/nginx/conf.d/selfheal.conf`
- **Logs**: `/var/log/nginx/`

#### Cockpit (Port 9090)

- **Purpose**: Web-based system administration
- **Access**: `https://<instance-ip>:9090`
- **Authentication**: System users (admin)

---

### 2. Monitoring & Observability

#### Node Exporter (Port 9100)

- **Purpose**: Prometheus metrics exporter
- **Metrics Endpoint**: `http://<instance-ip>:9100/metrics`
- **Service User**: `node_exporter` (non-privileged)
- **Auto-restart**: Enabled via systemd

#### Rsyslog

- **Purpose**: Centralized logging
- **Logs Location**: `/var/log/`
- **Custom Logs**:
  - `/var/log/selfheal-setup.log` - Deployment log
  - `/var/log/selfheal-recovery.log` - Self-healing events
  - `/var/log/uptime-simulator.log` - Failure injection log

---

### 3. Self-Healing Mechanism

#### Health Monitor Script

- **Location**: `/usr/local/bin/health-monitor.sh`
- **Schedule**: Every minute via cron
- **Monitored Services**:
  - nginx
  - docker
  - keepalived
  - firewalld

#### Recovery Process

1. Check if service is active
2. If down, log the failure
3. Attempt restart via systemd
4. Verify restart success
5. Log outcome (success/failure)

#### Uptime Simulator

- **Location**: `/usr/local/bin/uptime-simulator.sh`
- **Purpose**: Randomly stop services to test self-healing
- **Frequency**: Every 2-5 days (99.99% uptime simulation)
- **Background Process**: Runs as nohup daemon

---

### 4. Network Services

#### Keepalived (VRRP)

- **Purpose**: High availability with Virtual IP
- **Configuration**: `/etc/keepalived/keepalived.conf`
- **Features**:
  - Auto-detected primary network interface
  - Dynamic virtual IP based on subnet
  - VRRP authentication
  - Priority: 100 (MASTER state)

#### Unbound (Port 53)

- **Purpose**: Recursive DNS resolver
- **Configuration**: `/etc/unbound/unbound.conf`
- **Interface**: 127.0.0.1 (local only)

---

### 5. Container Runtime

#### Docker

- **Purpose**: Container orchestration
- **Configuration**: `/etc/docker/daemon.json`
- **Log Driver**: json-file (max 10MB, 3 files)
- **Socket**: `/var/run/docker.sock`

#### Podman

- **Purpose**: Daemonless container runtime
- **Rootless Support**: Yes
- **OCI Compliant**: Yes

---

### 6. Security Layer

#### Firewalld

- **Default Zone**: public
- **Allowed Services**:
  - http (80)
  - https (443)
  - cockpit (9090)
- **Allowed Ports**:
  - 9100/tcp (node_exporter)
- **State**: Persistent across reboots

#### Fail2ban

- **Purpose**: Intrusion prevention
- **Configuration**: `/etc/fail2ban/jail.local`
- **Jails Enabled**: SSH brute force protection
- **Ban Duration**: Default 10 minutes

#### Auditd

- **Purpose**: Security auditing
- **Watch Rules**:
  - `/etc/passwd` - Password file changes
- **Logs**: `/var/log/audit/audit.log`

#### SSH Hardening

- **Root Login**: Disabled
- **Authentication**: SSH key only (admin user)
- **Public Key**: Pre-configured in cloud-init

---

### 7. System Services

#### Chrony (NTP)

- **Purpose**: Time synchronization
- **Port**: 123/udp
- **Drift File**: `/var/lib/chrony/drift`

#### Postfix (SMTP)

- **Purpose**: Mail transfer agent
- **Port**: 25
- **Configuration**: Default local delivery

#### Tuned

- **Purpose**: System performance tuning
- **Profile**: `throughput-performance`
- **Optimization**: Network and disk I/O

---

## Deployment Flow

```bash
1. Cloud-init Initialization
   │
   ├─> Install packages (dnf)
   │
   ├─> Enable core services
   │
   ├─> Run setup script
   │   │
   │   ├─> Configure NGINX
   │   ├─> Configure Docker
   │   ├─> Configure Firewalld
   │   ├─> Configure Keepalived (auto-detect network)
   │   ├─> Harden SSH
   │   ├─> Configure Fail2ban
   │   ├─> Setup Logrotate
   │   ├─> Configure Auditd
   │   ├─> Apply Tuned profile
   │   ├─> Configure Unbound
   │   ├─> Install Node Exporter
   │   ├─> Setup Health Monitor (cron)
   │   ├─> Start Uptime Simulator
   │   └─> Finalize (sysctl, status file)
   │
   └─> System Ready
```

---

## Network Configuration

### Auto-Detection Logic

```bash
# Detect primary interface
PRIMARY_IFACE=$(ip route | grep default | awk '{print $5}' | head -n1)

# Detect subnet
SUBNET=$(ip -4 addr show $PRIMARY_IFACE | grep inet | awk '{print $2}' | cut -d'/' -f1 | cut -d'.' -f1-3)

# Generate virtual IP
VIRTUAL_IP="${SUBNET}.100"
```

### Typical Network Setup

- **Physical Interface**: auto-detected (eth0, ens3, etc.)
- **Virtual IP**: `<subnet>.100/24`
- **Gateway**: Auto-configured via DHCP/cloud-init
- **DNS**: Unbound (127.0.0.1) with upstream resolvers

---

## File Locations

### Configuration Files

- `/etc/nginx/conf.d/selfheal.conf` - NGINX config
- `/etc/docker/daemon.json` - Docker config
- `/etc/keepalived/keepalived.conf` - Keepalived config
- `/etc/fail2ban/jail.local` - Fail2ban config
- `/etc/logrotate.d/selfheal-app` - Log rotation
- `/etc/systemd/system/node_exporter.service` - Node Exporter service
- `/etc/selfheal-status` - Deployment status file

### Scripts

- `/usr/local/bin/health-monitor.sh` - Self-healing monitor
- `/usr/local/bin/uptime-simulator.sh` - Failure injector

### Logs

- `/var/log/selfheal-setup.log` - Initial setup
- `/var/log/selfheal-deploy.log` - Cloud-init deployment
- `/var/log/selfheal-recovery.log` - Recovery events
- `/var/log/uptime-simulator.log` - Simulated failures

---

## Security Considerations

### SELinux

- **Mode**: Enforcing
- **Policy**: targeted
- **Customization**: policycoreutils-python-utils installed

### Firewall

- **Default Policy**: DROP (implicit)
- **Allowed Services**: Only explicitly defined
- **Logging**: Enabled for denied packets

### User Security

- **Admin User**: Sudo without password (for automation)
- **Root Login**: Disabled via SSH
- **Authentication**: Public key only

### Service Isolation

- **Node Exporter**: Runs as dedicated user
- **Containers**: Rootless capable with Podman
- **Minimal Privileges**: Each service runs with least privilege

---

## Scaling Considerations

### Horizontal Scaling

- Deploy multiple instances with same cloud-init
- Use keepalived for HA (adjust priority values)
- Implement load balancer in front of NGINX

### Monitoring Integration

- Connect Prometheus to node_exporter endpoints
- Configure Grafana dashboards
- Set up alerting rules

### Log Aggregation

- Configure rsyslog to forward to central server
- Implement ELK/EFK stack
- Use structured logging for better analysis

---

## Performance Tuning

### Applied Optimizations

- **Tuned Profile**: throughput-performance
- **IP Forwarding**: Enabled
- **Docker Logging**: Limited to 30MB total
- **Log Rotation**: 7-day retention

### Further Tuning Options

- Adjust tuned profile based on workload
- Tune kernel parameters via sysctl
- Optimize Docker/Podman resources
- Configure NGINX worker processes

---

## Recovery Time Objectives (RTO)

- **Service Detection**: < 1 minute (cron interval)
- **Service Restart**: < 5 seconds (systemd)
- **Total Recovery**: < 90 seconds (typical)
- **Uptime Target**: 99.99% (simulated)

---

## Maintenance

### Regular Tasks

- Review logs: `/var/log/selfheal*.log`
- Check disk space: `df -h`
- Update packages: `dnf update`
- Rotate logs: Automatic via logrotate

### Backup Recommendations

- Configuration files: `/etc/`
- Custom scripts: `/usr/local/bin/`
- Logs: `/var/log/selfheal*.log`
- Status file: `/etc/selfheal-status`

---

## References

- [RHEL 9 Documentation](https://access.redhat.com/documentation/en-us/red_hat_enterprise_linux/9)
- [Cloud-init Documentation](https://cloudinit.readthedocs.io/)
- [Prometheus Node Exporter](https://github.com/prometheus/node_exporter)
- [Keepalived Documentation](https://www.keepalived.org/doc/)
