#!/usr/bin/env bash
# Explicit, disruptive self-healing test. Run only on a disposable lab host.
set -Eeuo pipefail

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
TARGET="${1:-localhost}"
TEST_SERVICE="${2:-nginx}"
SSH_USER="${SSH_USER:-ec2-user}"
WAIT_TIME="${WAIT_TIME:-75}"

# Do not allow arbitrary command fragments or unrelated services.
if [[ ! "$TEST_SERVICE" =~ ^(nginx|docker|firewalld)$ ]]; then
  printf '%b\n' "${RED}Unsupported test service: $TEST_SERVICE${NC}" >&2
  printf '%s\n' "Allowed services: nginx, docker, firewalld" >&2
  exit 2
fi
if [[ ! "$WAIT_TIME" =~ ^[0-9]+$ ]] || (( WAIT_TIME < 1 || WAIT_TIME > 600 )); then
  printf '%s\n' "WAIT_TIME must be an integer between 1 and 600." >&2
  exit 2
fi

print_msg() { printf '%b[%s]%b %s\n' "$BLUE" "$(date '+%H:%M:%S')" "$NC" "$*"; }
print_success() { printf '%b✓%b %s\n' "$GREEN" "$NC" "$*"; }
print_fail() { printf '%b✗%b %s\n' "$RED" "$NC" "$*"; }

run_cmd() {
  if [[ "$TARGET" == localhost ]]; then
    "$@"
  else
    ssh -o ConnectTimeout=5 "${SSH_USER}@${TARGET}" "$@"
  fi
}

printf '%b\n' "${BLUE}Self-Healing Test${NC}"
print_msg "Target: $TARGET | Service: $TEST_SERVICE"
print_msg "This test stops the selected service briefly. Continue only on a lab host."

if ! run_cmd systemctl is-active --quiet "$TEST_SERVICE"; then
  print_fail "$TEST_SERVICE is not active before the test"
  exit 1
fi
print_success "$TEST_SERVICE is initially active"

print_msg "Stopping $TEST_SERVICE"
run_cmd sudo systemctl stop "$TEST_SERVICE"
sleep 2
if run_cmd systemctl is-active --quiet "$TEST_SERVICE"; then
  print_fail "$TEST_SERVICE is still active after stop"
  exit 1
fi
print_success "$TEST_SERVICE stopped"

print_msg "Waiting up to ${WAIT_TIME}s for the systemd timer to recover it"
recovered=0
for ((i=1; i<=WAIT_TIME; i++)); do
  if run_cmd systemctl is-active --quiet "$TEST_SERVICE"; then
    recovered=1
    break
  fi
  sleep 1
done

if (( recovered == 1 )); then
  print_success "$TEST_SERVICE recovered automatically"
  run_cmd sudo tail -n 10 /var/log/selfheal-recovery.log || true
  exit 0
fi

print_fail "$TEST_SERVICE did not recover within ${WAIT_TIME}s"
run_cmd sudo tail -n 20 /var/log/selfheal-recovery.log || true
print_msg "Attempting manual restoration"
run_cmd sudo systemctl start "$TEST_SERVICE"
exit 1
