# RHEL 9 Self-Healing Lab

A learning lab for provisioning a RHEL 9 host, applying baseline hardening, monitoring selected systemd services, and validating recovery behavior. This repository is **not yet a production-ready HA platform**: real VRRP peer design, application-level readiness checks, retry budgets, alerting, and RHEL 9 integration testing remain separate milestones.

## V2 security and reliability baseline

- No embedded SSH public key, password, password hash, or passwordless sudo rule.
- Uses the cloud image's default login user and provider-injected EC2 key pair.
- SSH root login and password authentication are disabled after validating sshd configuration.
- Keepalived is not auto-configured: a VIP, peer topology, VRRP ID, and secret must come from an explicit HA design.
- Automatic failure injection is removed from normal deployment. Failure tests are explicit operator actions.
- Self-healing runs from a systemd timer, uses a lock, and manages only NGINX, Docker, and firewalld by default.
- Node Exporter binds to loopback. Do not expose port 9100 directly to the internet.
- Terraform requires a restricted SSH CIDR, uses IMDSv2, encrypts the root volume, and leaves remote metrics ingress disabled unless explicitly configured.

## Repository layout

- `configs/user-data`: cloud-init configuration and setup script
- `scripts/validate-deployment.sh`: post-deployment validation
- `scripts/test-selfhealing.sh`: explicit service recovery test
- `examples/terraform`: AWS example deployment

## AWS deployment

1. Create an EC2 key pair and keep its private key secure.
2. Set a restricted public IP or trusted VPN CIDR, e.g. `198.51.100.10/32` (replace with your real trusted CIDR).
3. Set the existing EC2 key pair name.
4. Review the plan before applying.

Create `terraform.tfvars` in `examples/terraform`:

```hcl
aws_region       = "us-east-1"
instance_type    = "t3.medium"
key_name         = "your-existing-keypair"
allowed_ssh_cidr = ["198.51.100.10/32"]
prometheus_cidr  = []
disk_size        = 20
environment      = "lab"
use_elastic_ip   = false
```

Then:

```bash
cd examples/terraform
terraform init
terraform fmt -check
terraform validate
terraform plan
# Inspect the plan before proceeding:
terraform apply
```

The RHEL AWS image's default login is commonly `ec2-user`; confirm the selected AMI's documented login user before connecting:

```bash
ssh -i /path/to/private-key ec2-user@<instance-ip>
```

Do not commit `terraform.tfvars`, private keys, state files, or credentials.

## Validation

On the instance:

```bash
sudo bash scripts/validate-deployment.sh localhost
```

For a remote host (assuming SSH access and the default user):

```bash
SSH_USER=ec2-user bash scripts/validate-deployment.sh <instance-ip>
```

Inspect logs:

```bash
sudo tail -100 /var/log/selfheal-setup.log
sudo tail -100 /var/log/selfheal-recovery.log
systemctl list-timers selfheal-monitor.timer
systemctl status selfheal-monitor.service
```

## Explicit recovery test

The test script intentionally stops a service. Run it only on a disposable lab host and only when a brief interruption is acceptable:

```bash
sudo bash scripts/test-selfhealing.sh localhost nginx
```

For remote execution, configure SSH access and the correct login user in your environment. This test is disruptive by design; it is never started automatically by cloud-init.

## Important limitations

- The `/health` endpoint currently verifies NGINX HTTP liveness only; it does not prove application readiness or dependency health.
- Node Exporter listens on `127.0.0.1:9100`. Remote Prometheus scraping requires a deliberately designed private path (for example, private networking plus firewall restrictions and an authenticated proxy).
- Keepalived is intentionally not enabled until at least two peers, a real unused VIP, interface, VRRP ID, and secret are supplied and validated.
- The AWS example is not a substitute for a reviewed VPC/subnet/route-table design.
- Run integration tests on an actual RHEL 9 image before treating this as deployable infrastructure.

## License

See [LICENSE](LICENSE).
