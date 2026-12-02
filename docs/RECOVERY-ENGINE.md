# Recovery Engine (V2)

## Purpose

The recovery engine monitors a deliberately small allowlist of systemd services and performs bounded recovery attempts. It is designed to avoid the classic restart loop where a broken service is restarted every minute forever.

This is a host-level recovery mechanism, not a replacement for application orchestration, an HA cluster, or an incident-management system.

## Execution flow

1. Acquire a process lock. A concurrent monitor invocation exits without doing work.
2. Load the root-owned data-only policy from `/etc/selfheal/monitor.conf`. The file is parsed as key/value data; it is never sourced or evaluated as shell code.
3. Check each configured service with systemd.
4. For NGINX, also call the configured HTTP liveness endpoint. Other services currently use systemd active state only.
5. Require a configured number of consecutive failed observations before attempting recovery.
6. Enforce a per-service cooldown and a rolling retry budget.
7. Open the circuit breaker when the retry budget is exhausted. Do not restart while the circuit remains open.
8. If a restart is attempted, verify service state again after the configured delay and write an audit-style event to the recovery log.

## Default policy

| Setting | Default | Meaning |
|---|---:|---|
| `MONITORED_SERVICES` | `nginx docker firewalld` | Explicit service allowlist |
| `FAILURE_THRESHOLD` | `2` | Consecutive failed checks before recovery |
| `MAX_RESTARTS` | `3` | Maximum restart attempts in the rolling window |
| `RETRY_WINDOW_SECONDS` | `600` | Rolling retry-budget window |
| `COOLDOWN_SECONDS` | `120` | Minimum time between restart attempts |
| `CIRCUIT_OPEN_SECONDS` | `600` | Circuit-breaker open duration |
| `VERIFY_DELAY_SECONDS` | `5` | Delay before post-restart verification |
| `NGINX_HEALTH_URL` | `http://127.0.0.1/health` | NGINX liveness endpoint |

Numeric values are range-validated. Unknown configuration keys and malformed values fail closed rather than being silently ignored.

## State and logs

- Policy: `/etc/selfheal/monitor.conf` (root-owned, mode 0600)
- State: `/var/lib/selfheal/<service>/` (root-owned, mode 0700)
- Log: `/var/log/selfheal-recovery.log`
- Lock: `/run/selfheal-health-monitor.lock`
- systemd unit: `selfheal-monitor.service`
- systemd timer: `selfheal-monitor.timer`

State files record consecutive failures, restart timestamps, last restart time, and circuit-open-until time. Do not edit these while the monitor is running.

## Operations

Inspect the timer and latest execution:

```bash
sudo systemctl status selfheal-monitor.timer
sudo systemctl status selfheal-monitor.service
sudo journalctl -u selfheal-monitor.service --since "1 hour ago"
sudo tail -n 100 /var/log/selfheal-recovery.log
```

Validate policy syntax by reviewing the values and running the monitor manually in a maintenance window:

```bash
sudo /usr/local/sbin/health-monitor.sh
```

To temporarily stop automatic recovery:

```bash
sudo systemctl disable --now selfheal-monitor.timer
```

Re-enable it after the cause is understood:

```bash
sudo systemctl enable --now selfheal-monitor.timer
```

## Test strategy

`tests/test-health-monitor.sh` runs in CI with mocked systemd, curl, date, sleep, and logger commands. It covers:

- Failure threshold prevents premature restart.
- Consecutive failures trigger recovery.
- Successful recovery is verified.
- Failed recovery consumes the retry budget.
- Circuit breaker prevents repeated restart attempts.

These are deterministic logic tests. They do not prove compatibility with a live RHEL 9 host, actual NGINX/Docker behavior, SELinux policy correctness, or AWS networking. Those require a disposable RHEL 9 integration environment.

## Known limitations and next work

- NGINX receives an HTTP liveness check; Docker and firewalld currently receive only systemd state checks.
- No dependency graph exists. For example, a Docker restart may affect workloads; the engine does not inspect container-level readiness.
- There is no alert delivery integration yet. Circuit-open events are written to the local log and system journal.
- Retry history and state are local to one host; there is no distributed coordination.
- There is no automatic rollback of a bad configuration.
- A production implementation should add application-specific readiness checks, notification routing, a documented manual circuit-reset procedure, and RHEL 9 integration tests before widening the service allowlist.
