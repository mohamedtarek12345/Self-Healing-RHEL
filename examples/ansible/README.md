# Ansible Playbook for RHEL 9 Self-Healing Lab

Validate and manage RHEL 9 Self-Healing Lab deployments using Ansible.

---

## Prerequisites

- Ansible >= 2.9
- SSH access to target hosts
- Python 3 on target hosts

---

## Installation

```bash
# Install Ansible
pip install ansible

# Or on RHEL/Fedora
sudo dnf install ansible
```

---

## Configuration

### 1. Update Inventory

Edit `inventory.ini` and add your hosts:

```ini
[rhel9_selfheal]
rhel9-lab-01 ansible_host=192.168.1.100
rhel9-lab-02 ansible_host=192.168.1.101

[rhel9_selfheal:vars]
ansible_user=admin
ansible_ssh_private_key_file=~/.ssh/id_rsa
```

### 2. Test Connectivity

```bash
ansible -i inventory.ini rhel9_selfheal -m ping
```

---

## Usage

### Validate Deployment

```bash
ansible-playbook -i inventory.ini deploy.yml
```

### Run on Specific Hosts

```bash
ansible-playbook -i inventory.ini deploy.yml --limit rhel9-lab-01
```

### Verbose Output

```bash
ansible-playbook -i inventory.ini deploy.yml -v
```

### Check Mode (Dry Run)

```bash
ansible-playbook -i inventory.ini deploy.yml --check
```

---

## Playbook Tasks

The playbook performs:

1. ✅ Wait for cloud-init completion
2. ✅ Check deployment status file
3. ✅ Verify all service states
4. ✅ Test NGINX health endpoint
5. ✅ Test Node Exporter metrics
6. ✅ Verify self-healing scripts
7. ✅ Check cron job configuration
8. ✅ Verify firewall rules
9. ✅ Confirm SELinux status
10. ✅ Check setup logs for errors

---

## Example Output

```bash
PLAY [Deploy and Validate RHEL 9 Self-Healing Lab] **********************

TASK [Wait for cloud-init to complete] **********************************
ok: [rhel9-lab-01]

TASK [Check service status] **********************************************
ok: [rhel9-lab-01] => (item=nginx)
ok: [rhel9-lab-01] => (item=docker)
ok: [rhel9-lab-01] => (item=keepalived)
...

TASK [Test NGINX health endpoint] ****************************************
ok: [rhel9-lab-01]

PLAY RECAP ***************************************************************
rhel9-lab-01               : ok=15   changed=0    unreachable=0    failed=0
```

---

## Advanced Usage

### Run Specific Tasks

```bash
ansible-playbook -i inventory.ini deploy.yml --tags "health_check"
```

### Gather Facts Only

```bash
ansible -i inventory.ini rhel9_selfheal -m setup
```

### Execute Ad-Hoc Commands

```bash
# Check disk space
ansible -i inventory.ini rhel9_selfheal -m shell -a "df -h"

# Restart service
ansible -i inventory.ini rhel9_selfheal -m systemd -a "name=nginx state=restarted" --become

# View logs
ansible -i inventory.ini rhel9_selfheal -m shell -a "tail -20 /var/log/selfheal-recovery.log"
```

---

## Integration with AWX/Tower

1. Create new project pointing to this repository
2. Create inventory with your hosts
3. Create job template using `deploy.yml`
4. Schedule periodic validation runs

---

## Troubleshooting

**Connection refused:**

```bash
# Test SSH manually
ssh admin@<host-ip>

# Check Ansible connectivity
ansible -i inventory.ini rhel9_selfheal -m ping -vvv
```

**Permission denied:**

```bash
# Verify SSH key
ansible -i inventory.ini rhel9_selfheal -m shell -a "whoami"

# Check sudo access
ansible -i inventory.ini rhel9_selfheal -m shell -a "sudo whoami" --become
```

---

For more information, see the [main documentation](../../README.md).
