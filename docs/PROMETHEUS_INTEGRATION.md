# Prometheus Integration Guide

How to integrate the RHEL 9 Self-Healing Lab with Prometheus monitoring.

---

## Node Exporter Metrics

The lab automatically installs and configures Node Exporter on port 9100.

### Available Metrics

- **System**: CPU, memory, disk, network
- **Process**: Running processes and their resources
- **Filesystem**: Disk usage and I/O
- **Network**: Interface statistics, connections
- **Time**: System clock drift

### Access Metrics

```bash
curl http://<instance-ip>:9100/metrics
```

---

## Prometheus Configuration

Add this job to your `prometheus.yml`:

```yaml
scrape_configs:
  - job_name: 'rhel9-selfheal'
    static_configs:
      - targets: ['<instance-ip>:9100']
        labels:
          instance: 'rhel9-selfheal'
          environment: 'lab'
```

---

## Alerting Rules

Example alert rules for `alerts.yml`:

```yaml
groups:
  - name: rhel9_selfheal
    interval: 30s
    rules:
      - alert: InstanceDown
        expr: up{job="rhel9-selfheal"} == 0
        for: 1m
        labels:
          severity: critical
        annotations:
          summary: "Instance {{ $labels.instance }} is down"

      - alert: HighCPU
        expr: 100 - (avg by(instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100) > 80
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High CPU usage on {{ $labels.instance }}"

      - alert: HighMemory
        expr: (node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) / node_memory_MemTotal_bytes * 100 > 85
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High memory usage on {{ $labels.instance }}"

      - alert: DiskSpaceLow
        expr: (node_filesystem_avail_bytes{mountpoint="/"} / node_filesystem_size_bytes{mountpoint="/"}) * 100 < 20
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Low disk space on {{ $labels.instance }}"
```

---

## Grafana Dashboards

### Recommended Dashboards

1. **Node Exporter Full**: Dashboard ID 1860
2. **Node Exporter Server Metrics**: Dashboard ID 11074

### Import Dashboard

```bash
# In Grafana UI
1. Navigate to Dashboards → Import
2. Enter Dashboard ID: 1860
3. Select Prometheus datasource
4. Click Import
```

---

## Custom Metrics

### Add Application Metrics

Create a custom exporter script:

```bash
#!/bin/bash
# /usr/local/bin/custom-metrics.sh

echo "# HELP selfheal_recoveries_total Total service recoveries"
echo "# TYPE selfheal_recoveries_total counter"
RECOVERIES=$(grep -c "recovered" /var/log/selfheal-recovery.log 2>/dev/null || echo 0)
echo "selfheal_recoveries_total $RECOVERIES"
```

Expose via Node Exporter textfile collector:

```bash
# Run periodically
*/5 * * * * /usr/local/bin/custom-metrics.sh > /var/lib/node_exporter/custom.prom
```

---

For more information, see [Prometheus Documentation](https://prometheus.io/docs/)
