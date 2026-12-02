#!/usr/bin/env bash
# RHEL 9 Self-Healing Lab - deployment validation
set -uo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
PASSED=0; FAILED=0; WARNINGS=0
TARGET="${1:-localhost}"
SSH_USER="${SSH_USER:-ec2-user}"

print_header() { printf '\n%b\n%s\n%b\n' "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}" "$1" "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; }
check_pass() { printf '%b %s\n' "${GREEN}✓${NC}" "$1"; PASSED=$((PASSED + 1)); }
check_fail() { printf '%b %s\n' "${RED}✗${NC}" "$1"; FAILED=$((FAILED + 1)); }
check_warn() { printf '%b %s\n' "${YELLOW}⚠${NC}" "$1"; WARNINGS=$((WARNINGS + 1)); }

run_cmd() {
  if [[ "$TARGET" == localhost ]]; then
    bash -c "$1"
  else
    ssh -o ConnectTimeout=5 "${SSH_USER}@${TARGET}" "$1"
  fi
}

print_header "RHEL 9 Self-Healing Lab - Validation"
printf 'Target: %s\nStarted: %s\n' "$TARGET" "$(date)"

if [[ "$TARGET" != localhost ]]; then
  if run_cmd "true"; then check_pass "SSH connection successful"; else check_fail "Cannot connect via SSH"; exit 1; fi
fi

print_header "Cloud-Init and Deployment"
if run_cmd "cloud-init status --wait"; then check_pass "Cloud-init completed"; else check_fail "Cloud-init reported an error"; fi
if run_cmd "test -s /etc/selfheal-status"; then check_pass "Deployment status file exists"; else check_fail "Deployment status file missing"; fi

print_header "Managed Services"
SERVICES=(nginx docker firewalld fail2ban chronyd rsyslog tuned postfix unbound auditd node_exporter selfheal-monitor.timer)
for service in "${SERVICES[@]}"; do
  if run_cmd "systemctl is-active --quiet '$service'"; then check_pass "$service active"; else check_fail "$service inactive"; fi
done

print_header "HTTP and Metrics"
if run_cmd "curl --fail --silent http://127.0.0.1/health"; then check_pass "NGINX health endpoint responds"; else check_fail "NGINX health endpoint failed"; fi
if run_cmd "curl --fail --silent http://127.0.0.1:9100/metrics | grep -q '^# HELP'"; then check_pass "Node Exporter metrics available on loopback"; else check_fail "Node Exporter metrics unavailable"; fi

print_header "Security"
if run_cmd "getenforce | grep -qx Enforcing"; then check_pass "SELinux enforcing"; else check_fail "SELinux is not enforcing"; fi
if run_cmd "sshd -t"; then check_pass "sshd configuration syntax valid"; else check_fail "sshd configuration invalid"; fi
if run_cmd "grep -Eq '^PermitRootLogin no$' /etc/ssh/sshd_config.d/60-selfheal-hardening.conf"; then check_pass "SSH root login disabled"; else check_fail "SSH root login policy missing"; fi
if run_cmd "grep -Eq '^PasswordAuthentication no$' /etc/ssh/sshd_config.d/60-selfheal-hardening.conf"; then check_pass "SSH password authentication disabled"; else check_fail "SSH password authentication policy missing"; fi
if run_cmd "! firewall-cmd --list-ports | grep -Eq '(^| )9100/tcp( |$)'"; then check_pass "Node Exporter port is not exposed by firewalld"; else check_fail "Node Exporter port is publicly opened in firewalld"; fi

print_header "Self-Healing"
if run_cmd "test -x /usr/local/sbin/health-monitor.sh"; then check_pass "Health monitor executable"; else check_fail "Health monitor missing"; fi
if run_cmd "systemctl is-enabled --quiet selfheal-monitor.timer"; then check_pass "systemd monitor timer enabled"; else check_fail "systemd monitor timer not enabled"; fi
if run_cmd "test ! -e /usr/local/bin/uptime-simulator.sh"; then check_pass "Automatic failure injector absent"; else check_fail "Automatic failure injector is installed"; fi

print_header "Summary"
printf 'Passed: %s\nWarnings: %s\nFailed: %s\n' "$PASSED" "$WARNINGS" "$FAILED"
if (( FAILED == 0 )); then printf '%b\n' "${GREEN}Validation successful${NC}"; exit 0; fi
printf '%b\n' "${RED}Validation failed${NC}"; exit 1
