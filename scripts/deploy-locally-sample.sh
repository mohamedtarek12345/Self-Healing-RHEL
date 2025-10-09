#!/bin/bash
# RHEL9 Self-Healing Lab - KVM/libvirt Deployment Script
set -euo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Configuration
VM_NAME="rhel9-selfheal"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
USER_DATA="${SCRIPT_DIR}/../configs/user-data"
META_DATA="${SCRIPT_DIR}/../configs/meta-data"

# Default RHEL9 ISO path - ADJUST THIS BEFORE USE
RHEL9_ISO="${RHEL9_ISO:-/path/to/your/rhel9.iso}"

# Function to print colored messages
print_msg() {
    local color=$1
    shift
    echo -e "${color}$@${NC}"
}

# Check prerequisites
print_msg "$YELLOW" "🔍 Checking prerequisites..."

if ! command -v virt-install &> /dev/null; then
    print_msg "$RED" "❌ ERROR: virt-install not found. Install libvirt and virt-install first."
    print_msg "$YELLOW" "   Run: sudo dnf install -y libvirt virt-install"
    exit 1
fi

if ! systemctl is-active --quiet libvirtd; then
    print_msg "$YELLOW" "⚠️  libvirtd is not running. Starting..."
    sudo systemctl start libvirtd || {
        print_msg "$RED" "❌ Failed to start libvirtd"
        exit 1
    }
fi

# Validate RHEL9 ISO path
if [ ! -f "$RHEL9_ISO" ]; then
    print_msg "$RED" "❌ ERROR: RHEL9 ISO not found at: $RHEL9_ISO"
    print_msg "$YELLOW" "   Please set the RHEL9_ISO environment variable or edit this script."
    print_msg "$YELLOW" "   Example: export RHEL9_ISO=/path/to/rhel-9.x-x86_64-dvd.iso"
    exit 1
fi

# Validate cloud-init files
if [ ! -f "$USER_DATA" ]; then
    print_msg "$RED" "❌ ERROR: user-data not found at: $USER_DATA"
    exit 1
fi

if [ ! -f "$META_DATA" ]; then
    print_msg "$RED" "❌ ERROR: meta-data not found at: $META_DATA"
    exit 1
fi

# Check if VM already exists
if virsh list --all | grep -q "$VM_NAME"; then
    print_msg "$YELLOW" "⚠️  VM '$VM_NAME' already exists."
    read -p "   Do you want to destroy and recreate it? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        virsh destroy "$VM_NAME" 2>/dev/null || true
        virsh undefine "$VM_NAME" --remove-all-storage 2>/dev/null || true
        print_msg "$GREEN" "✅ Existing VM removed."
    else
        print_msg "$YELLOW" "   Aborted."
        exit 0
    fi
fi

print_msg "$GREEN" "✅ All prerequisites met."
print_msg "$YELLOW" "🚀 Launching VM: $VM_NAME"
print_msg "$YELLOW" "   ISO: $RHEL9_ISO"
print_msg "$YELLOW" "   Memory: 4GB"
print_msg "$YELLOW" "   vCPUs: 2"
print_msg "$YELLOW" "   Disk: 20GB"

# Launch VM
virt-install \
  --name "$VM_NAME" \
  --memory 4096 \
  --vcpus 2 \
  --disk size=20 \
  --os-variant rhel9.0 \
  --cdrom "$RHEL9_ISO" \
  --cloud-init user-data="$USER_DATA",meta-data="$META_DATA" \
  --network network=default \
  --graphics none \
  --console pty,target_type=serial \
  --wait 0

print_msg "$GREEN" "✅ VM launched successfully!"
print_msg "$YELLOW" "📊 Monitor deployment:"
print_msg "$YELLOW" "   - Console: virsh console $VM_NAME"
print_msg "$YELLOW" "   - Status:  virsh list --all"
print_msg "$YELLOW" "   - IP:      virsh domifaddr $VM_NAME"
print_msg "$YELLOW" ""
print_msg "$YELLOW" "📝 After boot, check:"
print_msg "$YELLOW" "   - curl http://<vm-ip>/health"
print_msg "$YELLOW" "   - ssh admin@<vm-ip>"
print_msg "$YELLOW" "   - tail -f /var/log/selfheal-setup.log"
