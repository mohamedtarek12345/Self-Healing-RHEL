# Performance Tuning Guide

Optimize the RHEL 9 Self-Healing Lab for your workload.

---

## System Tuning

### Tuned Profiles

The lab uses `throughput-performance` by default. Change based on workload:

```bash
# List available profiles
tuned-adm list

# Network-focused
sudo tuned-adm profile network-latency

# Compute-focused
sudo tuned-adm profile cpu-partitioning

# Balanced (default for most)
sudo tuned-adm profile balanced

# Virtual guest optimization
sudo tuned-adm profile virtual-guest
```

### Kernel Parameters

Edit `/etc/sysctl.conf`:

```bash
# Network optimization
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 8192
net.ipv4.tcp_tw_reuse = 1
net.ipv4.ip_local_port_range = 1024 65535

# Memory optimization
vm.swappiness = 10
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5

# File system optimization
fs.file-max = 2097152

# Apply changes
sudo sysctl -p
```

---

## NGINX Optimization

### Worker Processes

Edit `/etc/nginx/nginx.conf`:

```nginx
# Set to number of CPU cores
worker_processes auto;

# Max connections per worker
events {
    worker_connections 4096;
    use epoll;
}

# Connection handling
http {
    keepalive_timeout 65;
    keepalive_requests 100;
    
    # Enable compression
    gzip on;
    gzip_vary on;
    gzip_types text/plain text/css application/json application/javascript;
    
    # Buffer sizes
    client_body_buffer_size 128k;
    client_max_body_size 10m;
}
```

Restart NGINX:

```bash
sudo nginx -t
sudo systemctl restart nginx
```

### Caching

Add caching configuration:

```nginx
http {
    proxy_cache_path /var/cache/nginx levels=1:2 keys_zone=my_cache:10m max_size=1g inactive=60m;
    
    server {
        location / {
            proxy_cache my_cache;
            proxy_cache_valid 200 60m;
            proxy_cache_use_stale error timeout http_500 http_502 http_503 http_504;
        }
    }
}
```

---

## Docker Optimization

### Storage Driver

Check current driver:

```bash
docker info | grep "Storage Driver"
```

Optimize for overlay2 in `/etc/docker/daemon.json`:

```json
{
  "storage-driver": "overlay2",
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  },
  "default-ulimits": {
    "nofile": {
      "Name": "nofile",
      "Hard": 64000,
      "Soft": 64000
    }
  }
}
```

### Resource Limits

Set defaults in `/etc/docker/daemon.json`:

```json
{
  "default-ulimits": {
    "memlock": { "Hard": -1, "Name": "memlock", "Soft": -1 }
  }
}
```

---

## Monitoring Optimization

### Node Exporter

Disable unnecessary collectors:

```bash
# Edit systemd service
sudo systemctl edit node_exporter

# Add:
[Service]
ExecStart=
ExecStart=/usr/local/bin/node_exporter \
  --no-collector.arp \
  --no-collector.bcache \
  --no-collector.bonding \
  --no-collector.ipvs
```

### Log Rotation

Optimize logrotate in `/etc/logrotate.d/selfheal-app`:

```bash
/var/log/selfheal*.log {
    size 100M
    rotate 7
    compress
    delaycompress
    missingok
    notifempty
    create 0644 root root
}
```

---

## Network Optimization

### Firewalld

For high traffic, consider using nftables directly or tuning firewalld:

```bash
# Reload without interruption
sudo firewall-cmd --reload

# Optimize rule matching
sudo firewall-cmd --permanent --set-log-denied=off
```

### TCP BBR Congestion Control

Enable BBR for better throughput:

```bash
echo "net.core.default_qdisc=fq" | sudo tee -a /etc/sysctl.conf
echo "net.ipv4.tcp_congestion_control=bbr" | sudo tee -a /etc/sysctl.conf
sudo sysctl -p
```

Verify:

```bash
sysctl net.ipv4.tcp_congestion_control
```

---

## Database Optimization (If Adding DB)

### PostgreSQL

```bash
# In postgresql.conf
shared_buffers = 256MB
effective_cache_size = 1GB
maintenance_work_mem = 64MB
checkpoint_completion_target = 0.9
wal_buffers = 16MB
default_statistics_target = 100
random_page_cost = 1.1
effective_io_concurrency = 200
```

### MySQL/MariaDB

```bash
# In my.cnf
innodb_buffer_pool_size = 512M
innodb_log_file_size = 128M
max_connections = 200
query_cache_size = 32M
```

---

## Self-Healing Optimization

### Health Monitor Frequency

Edit health monitor cron:

```bash
# Current: every minute
* * * * * /usr/local/bin/health-monitor.sh

# Less frequent (every 5 minutes)
*/5 * * * * /usr/local/bin/health-monitor.sh

# More frequent (every 30 seconds) - requires additional cron
* * * * * /usr/local/bin/health-monitor.sh
* * * * * sleep 30; /usr/local/bin/health-monitor.sh
```

### Parallel Service Checks

Optimize health monitor script:

```bash
#!/bin/bash
SERVICES=("nginx" "docker" "keepalived" "firewalld")
LOG="/var/log/selfheal-recovery.log"

# Parallel checking
for svc in "${SERVICES[@]}"; do
    (
        if ! systemctl is-active --quiet $svc; then
            echo "[$(date)] $svc is down. Restarting..." >> $LOG
            systemctl restart $svc
        fi
    ) &
done
wait
```

---

## Storage Optimization

### Trim/Discard for SSDs

Enable periodic trim:

```bash
sudo systemctl enable --now fstrim.timer
```

### Disable Access Time Updates

Edit `/etc/fstab`:

```bash
UUID=xxx / xfs defaults,noatime,nodiratime 0 1
```

---

## Memory Optimization

### Transparent Huge Pages

For certain workloads, disable THP:

```bash
echo never | sudo tee /sys/kernel/mm/transparent_hugepage/enabled
echo never | sudo tee /sys/kernel/mm/transparent_hugepage/defrag

# Make persistent
sudo grubby --update-kernel=ALL --args="transparent_hugepage=never"
```

### Huge Pages (for large memory apps)

```bash
# Reserve 512 huge pages (1GB)
echo 512 | sudo tee /proc/sys/vm/nr_hugepages

# Make persistent
echo "vm.nr_hugepages = 512" | sudo tee -a /etc/sysctl.conf
```

---

## Benchmarking

### Network Performance

```bash
# Install tools
sudo dnf install -y iperf3 netperf

# Server side
iperf3 -s

# Client side
iperf3 -c <server-ip> -t 60
```

### Disk Performance

```bash
# Install fio
sudo dnf install -y fio

# Test sequential write
fio --name=seqwrite --rw=write --bs=1m --size=1g --numjobs=1

# Test random read
fio --name=randread --rw=randread --bs=4k --size=1g --numjobs=4
```

### Web Server Performance

```bash
# Install Apache Bench
sudo dnf install -y httpd-tools

# Test NGINX
ab -n 10000 -c 100 http://localhost/health
```

---

## Monitoring Performance Impact

### Check Resource Usage

```bash
# Overall system
htop

# Per-service
systemctl status nginx --no-pager
systemd-cgtop

# I/O statistics
iostat -x 1

# Network statistics
sar -n DEV 1
```

### Identify Bottlenecks

```bash
# CPU bottlenecks
mpstat -P ALL 1

# Memory bottlenecks
vmstat 1

# Disk I/O bottlenecks
iotop

# Network bottlenecks
iftop
```

---

## Production Recommendations

### For < 100 concurrent users

- Default configuration is sufficient
- Enable basic caching

### For 100-1000 concurrent users

- Increase NGINX worker connections to 4096
- Enable compression and caching
- Optimize kernel parameters
- Use BBR congestion control

### For 1000+ concurrent users

- Scale horizontally (multiple instances)
- Use load balancer
- Dedicated database servers
- Redis/Memcached for session management
- CDN for static content

---

## Rollback Changes

Keep backups before tuning:

```bash
# Backup configurations
sudo cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.bak
sudo cp /etc/sysctl.conf /etc/sysctl.conf.bak
sudo cp /etc/docker/daemon.json /etc/docker/daemon.json.bak

# Restore if needed
sudo cp /etc/nginx/nginx.conf.bak /etc/nginx/nginx.conf
sudo systemctl restart nginx
```

---

For more information, see [ARCHITECTURE.md](ARCHITECTURE.md).
