#!/bin/bash
# RHEL 9 Self-Healing Lab - Deployment Validation Script
# Run this script after deployment to verify all components are working

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
PASSED=0
FAILED=0
WARNINGS=0

# Functions
print_header() {
    echo -e "\n${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

check_pass() {
    echo -e "${GREEN}✓${NC} $1"
    ((PASSED++))
}

check_fail() {
    echo -e "${RED}✗${NC} $1"
    ((FAILED++))
}

check_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
    ((WARNINGS++))
}

# Get target host
if [ -z "$1" ]; then
    TARGET="localhost"
else
    TARGET="$1"
fi

if [ "$TARGET" != "localhost" ]; then
    SSH_CMD="ssh -o ConnectTimeout=5 admin@$TARGET"
    SCP_CMD="scp -o ConnectTimeout=5"
else
    SSH_CMD=""
    SCP_CMD=""
fi

print_header "RHEL 9 Self-Healing Lab - Validation Script"
echo "Target: $TARGET"
echo "Started: $(date)"

# Test SSH connectivity
if [ "$TARGET" != "localhost" ]; then
    print_header "Testing SSH Connectivity"
    if $SSH_CMD "echo 'SSH OK'" &>/dev/null; then
        check_pass "SSH connection successful"
    else
        check_fail "Cannot connect via SSH to $TARGET"
        echo -e "${RED}Validation cannot continue without SSH access${NC}"
        exit 1
    fi
fi

# Helper function to run commands
run_cmd() {
    if [ "$TARGET" = "localhost" ]; then
        eval "$1"
    else
        $SSH_CMD "$1"
    fi
}

# Check cloud-init status
print_header "Cloud-Init Status"
if run_cmd "cloud-init status 2>/dev/null | grep -q 'status: done'"; then
    check_pass "Cloud-init completed successfully"
else
    check_warn "Cloud-init may still be running or failed"
fi

# Check deployment status file
print_header "Deployment Status"
if run_cmd "test -f /etc/selfheal-status"; then
    check_pass "Deployment status file exists"
    echo ""
    run_cmd "cat /etc/selfheal-status" | sed 's/^/    /'
else
    check_fail "Deployment status file not found"
fi

# Check services
print_header "Service Status"
SERVICES=("nginx" "docker" "keepalived" "firewalld" "fail2ban" "chronyd" "rsyslog" "tuned" "postfix" "unbound" "auditd" "node_exporter")

for service in "${SERVICES[@]}"; do
    if run_cmd "systemctl is-active --quiet $service"; then
        check_pass "$service is running"
    else
        if [ "$service" = "keepalived" ]; then
            check_warn "$service is not running (expected for single instance without VRRP peer)"
        else
            check_fail "$service is not running"
        fi
    fi
done

# Check NGINX health endpoint
print_header "HTTP Health Checks"
if run_cmd "curl -s -o /dev/null -w '%{http_code}' http://localhost/health | grep -q 200"; then
    check_pass "NGINX health endpoint responding"
else
    check_fail "NGINX health endpoint not responding"
fi

# Check Node Exporter
print_header "Monitoring"
if run_cmd "curl -s http://localhost:9100/metrics | head -1 | grep -q '^#'"; then
    check_pass "Node Exporter metrics available"
else
    check_fail "Node Exporter metrics not available"
fi

# Check firewall
print_header "Firewall Configuration"
if run_cmd "firewall-cmd --list-services | grep -q http"; then
    check_pass "HTTP service allowed in firewall"
else
    check_fail "HTTP service not allowed in firewall"
fi

if run_cmd "firewall-cmd --list-services | grep -q https"; then
    check_pass "HTTPS service allowed in firewall"
else
    check_fail "HTTPS service not allowed in firewall"
fi

if run_cmd "firewall-cmd --list-ports | grep -q 9100"; then
    check_pass "Node Exporter port (9100) open"
else
    check_warn "Node Exporter port (9100) not open in firewall"
fi

# Check self-healing components
print_header "Self-Healing Components"
if run_cmd "test -x /usr/local/bin/health-monitor.sh"; then
    check_pass "Health monitor script exists and is executable"
else
    check_fail "Health monitor script missing or not executable"
fi

if run_cmd "test -x /usr/local/bin/uptime-simulator.sh"; then
    check_pass "Uptime simulator script exists and is executable"
else
    check_fail "Uptime simulator script missing or not executable"
fi

if run_cmd "crontab -l | grep -q health-monitor.sh"; then
    check_pass "Health monitor cron job configured"
else
    check_fail "Health monitor cron job not configured"
fi

if run_cmd "pgrep -f uptime-simulator.sh" &>/dev/null; then
    check_pass "Uptime simulator process running"
else
    check_warn "Uptime simulator process not found"
fi

# Check logs
print_header "Log Files"
LOGS=("/var/log/selfheal-setup.log" "/var/log/selfheal-deploy.log")

for log in "${LOGS[@]}"; do
    if run_cmd "test -f $log"; then
        check_pass "$log exists"
    else
        check_warn "$log not found"
    fi
done

# Check for errors in setup log
if run_cmd "test -f /var/log/selfheal-setup.log"; then
    ERROR_COUNT=$(run_cmd "grep -c 'ERROR' /var/log/selfheal-setup.log 2>/dev/null || echo 0")
    if [ "$ERROR_COUNT" -eq 0 ]; then
        check_pass "No errors in setup log"
    else
        check_warn "$ERROR_COUNT error(s) found in setup log"
    fi
fi

# Check SELinux
print_header "Security"
if run_cmd "getenforce | grep -q Enforcing"; then
    check_pass "SELinux is in Enforcing mode"
else
    check_warn "SELinux is not in Enforcing mode"
fi

# Check SSH hardening
if run_cmd "grep -q '^PermitRootLogin no' /etc/ssh/sshd_config"; then
    check_pass "Root login via SSH is disabled"
else
    check_warn "Root login via SSH may be enabled"
fi

# Check disk space
print_header "System Resources"
DISK_USAGE=$(run_cmd "df -h / | tail -1 | awk '{print \$5}' | sed 's/%//'")
if [ "$DISK_USAGE" -lt 80 ]; then
    check_pass "Disk usage is acceptable ($DISK_USAGE%)"
else
    check_warn "Disk usage is high ($DISK_USAGE%)"
fi

# Check memory
MEM_AVAILABLE=$(run_cmd "free -m | grep Mem | awk '{print \$7}'")
if [ "$MEM_AVAILABLE" -gt 500 ]; then
    check_pass "Memory available: ${MEM_AVAILABLE}MB"
else
    check_warn "Low memory available: ${MEM_AVAILABLE}MB"
fi

# Network configuration
print_header "Network Configuration"
PRIMARY_IFACE=$(run_cmd "ip route | grep default | awk '{print \$5}' | head -n1")
if [ -n "$PRIMARY_IFACE" ]; then
    check_pass "Primary interface detected: $PRIMARY_IFACE"
else
    check_fail "Could not detect primary interface"
fi

# Summary
print_header "Validation Summary"
echo -e "Target: ${BLUE}$TARGET${NC}"
echo -e "Completed: $(date)"
echo ""
echo -e "${GREEN}Passed:${NC}   $PASSED"
echo -e "${YELLOW}Warnings:${NC} $WARNINGS"
echo -e "${RED}Failed:${NC}   $FAILED"
echo ""

if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✓ Deployment validation successful!${NC}"
    exit 0
else
    echo -e "${RED}✗ Deployment validation failed with $FAILED error(s)${NC}"
    echo -e "${YELLOW}Review logs: /var/log/selfheal*.log${NC}"
    exit 1
fi
