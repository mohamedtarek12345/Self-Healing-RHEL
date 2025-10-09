#!/bin/bash
# RHEL 9 Self-Healing Lab - Self-Healing Test Script
# This script tests the self-healing mechanism by stopping services

set -e

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Configuration
TARGET="${1:-localhost}"
TEST_SERVICE="${2:-nginx}"
WAIT_TIME=70  # Wait for cron to run (runs every minute)

print_msg() {
    echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"
}

print_success() {
    echo -e "${GREEN}✓${NC} $1"
}

print_fail() {
    echo -e "${RED}✗${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# SSH helper
run_cmd() {
    if [ "$TARGET" = "localhost" ]; then
        eval "$1"
    else
        ssh admin@$TARGET "$1"
    fi
}

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}Self-Healing Test${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
print_msg "Target: $TARGET"
print_msg "Test Service: $TEST_SERVICE"
echo ""

# Check if service is running
print_msg "Checking initial service status..."
if run_cmd "systemctl is-active --quiet $TEST_SERVICE"; then
    print_success "$TEST_SERVICE is running"
else
    print_fail "$TEST_SERVICE is not running initially"
    exit 1
fi

# Stop the service
print_msg "Stopping $TEST_SERVICE to test self-healing..."
run_cmd "sudo systemctl stop $TEST_SERVICE"
sleep 2

# Verify service is stopped
if run_cmd "systemctl is-active --quiet $TEST_SERVICE"; then
    print_fail "$TEST_SERVICE is still running after stop command"
    exit 1
else
    print_success "$TEST_SERVICE stopped successfully"
fi

# Wait for health monitor to detect and fix
print_msg "Waiting ${WAIT_TIME} seconds for health monitor to detect and restart..."
for i in $(seq $WAIT_TIME -1 1); do
    echo -ne "\r${YELLOW}⏳${NC} Time remaining: ${i}s "
    sleep 1
done
echo ""

# Check if service recovered
print_msg "Checking if service recovered..."
sleep 2

if run_cmd "systemctl is-active --quiet $TEST_SERVICE"; then
    print_success "$TEST_SERVICE has been automatically restarted!"
    echo ""
    print_msg "Checking recovery log..."
    echo ""
    run_cmd "sudo tail -5 /var/log/selfheal-recovery.log" | sed 's/^/    /'
    echo ""
    print_success "Self-healing test PASSED ✓"
    exit 0
else
    print_fail "$TEST_SERVICE did not recover"
    echo ""
    print_msg "Checking recovery log for errors..."
    echo ""
    run_cmd "sudo tail -10 /var/log/selfheal-recovery.log" | sed 's/^/    /'
    echo ""
    print_msg "Checking cron status..."
    run_cmd "systemctl status crond --no-pager | head -10" | sed 's/^/    /'
    echo ""
    print_fail "Self-healing test FAILED ✗"
    
    # Restore service manually
    print_msg "Restoring service manually..."
    run_cmd "sudo systemctl start $TEST_SERVICE"
    
    exit 1
fi
