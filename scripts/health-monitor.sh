#!/usr/bin/env bash
# RHEL 9 Self-Healing Recovery Engine
# Bounded, auditable service recovery with a rolling retry budget and circuit breaker.
set -Eeuo pipefail

CONFIG_FILE="${SELFHEAL_CONFIG:-/etc/selfheal/monitor.conf}"
STATE_DIR="${SELFHEAL_STATE_DIR:-/var/lib/selfheal}"
LOG_FILE="${SELFHEAL_LOG_FILE:-/var/log/selfheal-recovery.log}"
LOCK_FILE="${SELFHEAL_LOCK_FILE:-/run/selfheal-health-monitor.lock}"
SYSTEMCTL_BIN="${SYSTEMCTL_BIN:-systemctl}"
CURL_BIN="${CURL_BIN:-curl}"

MONITORED_SERVICES="nginx docker firewalld"
FAILURE_THRESHOLD=2
MAX_RESTARTS=3
RETRY_WINDOW_SECONDS=600
COOLDOWN_SECONDS=120
CIRCUIT_OPEN_SECONDS=600
VERIFY_DELAY_SECONDS=5
NGINX_HEALTH_URL="http://127.0.0.1/health"

log() {
  local level="$1"; shift
  local message="$*"
  printf '[%s] [%s] %s\n' "$(date --iso-8601=seconds)" "$level" "$message" >>"$LOG_FILE"
  logger -t selfheal-monitor -- "[$level] $message" 2>/dev/null || true
}

fail() {
  log ERROR "$*"
  exit 1
}

load_config() {
  [[ -r "$CONFIG_FILE" ]] || return 0
  while IFS='=' read -r key value || [[ -n "${key:-}" ]]; do
    [[ -z "${key:-}" || "$key" == \#* ]] && continue
    value="${value%$'\r'}"
    case "$key" in
      MONITORED_SERVICES) MONITORED_SERVICES="$value" ;;
      FAILURE_THRESHOLD) FAILURE_THRESHOLD="$value" ;;
      MAX_RESTARTS) MAX_RESTARTS="$value" ;;
      RETRY_WINDOW_SECONDS) RETRY_WINDOW_SECONDS="$value" ;;
      COOLDOWN_SECONDS) COOLDOWN_SECONDS="$value" ;;
      CIRCUIT_OPEN_SECONDS) CIRCUIT_OPEN_SECONDS="$value" ;;
      VERIFY_DELAY_SECONDS) VERIFY_DELAY_SECONDS="$value" ;;
      NGINX_HEALTH_URL) NGINX_HEALTH_URL="$value" ;;
      *) fail "Unknown configuration key: $key" ;;
    esac
  done <"$CONFIG_FILE"
}

is_uint() { [[ "$1" =~ ^[0-9]+$ ]]; }

validate_config() {
  local value
  for value in "$FAILURE_THRESHOLD" "$MAX_RESTARTS" "$RETRY_WINDOW_SECONDS" "$COOLDOWN_SECONDS" "$CIRCUIT_OPEN_SECONDS" "$VERIFY_DELAY_SECONDS"; do
    is_uint "$value" || fail "Configuration values must be non-negative integers"
  done
  (( FAILURE_THRESHOLD >= 1 && FAILURE_THRESHOLD <= 10 )) || fail "FAILURE_THRESHOLD must be 1..10"
  (( MAX_RESTARTS >= 1 && MAX_RESTARTS <= 20 )) || fail "MAX_RESTARTS must be 1..20"
  (( RETRY_WINDOW_SECONDS >= 60 && RETRY_WINDOW_SECONDS <= 86400 )) || fail "RETRY_WINDOW_SECONDS must be 60..86400"
  (( COOLDOWN_SECONDS >= 30 && COOLDOWN_SECONDS <= 3600 )) || fail "COOLDOWN_SECONDS must be 30..3600"
  (( CIRCUIT_OPEN_SECONDS >= 60 && CIRCUIT_OPEN_SECONDS <= 86400 )) || fail "CIRCUIT_OPEN_SECONDS must be 60..86400"
  (( VERIFY_DELAY_SECONDS <= 60 )) || fail "VERIFY_DELAY_SECONDS must be <=60"
  [[ "$NGINX_HEALTH_URL" =~ ^https?://[A-Za-z0-9._:/-]+$ ]] || fail "NGINX_HEALTH_URL must be a simple HTTP(S) URL"
  [[ "$MONITORED_SERVICES" =~ ^[a-zA-Z0-9_.@-]+([[:space:]]+[a-zA-Z0-9_.@-]+)*$ ]] || fail "MONITORED_SERVICES contains invalid characters"
}

service_healthy() {
  local service="$1"
  "$SYSTEMCTL_BIN" is-active --quiet "$service" || return 1
  if [[ "$service" == nginx ]]; then
    "$CURL_BIN" --fail --silent --max-time 3 "$NGINX_HEALTH_URL" >/dev/null
  fi
}

process_service() {
  local service="$1"
  local service_dir="$STATE_DIR/$service"
  local failures_file="$service_dir/consecutive-failures"
  local attempts_file="$service_dir/restart-attempts"
  local last_restart_file="$service_dir/last-restart"
  local circuit_file="$service_dir/circuit-open-until"
  local now failures attempts last_restart circuit_until cutoff

  [[ "$service" =~ ^[a-zA-Z0-9_.@-]+$ ]] || fail "Invalid service name: $service"
  install -d -m 0700 "$service_dir"
  now="$(date +%s)"

  if service_healthy "$service"; then
    if [[ -s "$failures_file" ]]; then
      printf '0\n' >"$failures_file"
      log INFO "$service health restored; consecutive failure counter reset"
    fi
    if [[ -s "$circuit_file" ]]; then
      read -r circuit_until <"$circuit_file"
      is_uint "$circuit_until" || circuit_until=0
      if (( now >= circuit_until )); then
        rm -f "$circuit_file"
        log INFO "$service circuit breaker closed after healthy observation"
      fi
    fi
    return 0
  fi

  failures=0
  [[ -s "$failures_file" ]] && read -r failures <"$failures_file"
  is_uint "$failures" || failures=0
  failures=$((failures + 1))
  printf '%s\n' "$failures" >"$failures_file"
  log WARN "$service unhealthy (consecutive failure $failures/$FAILURE_THRESHOLD)"

  if (( failures < FAILURE_THRESHOLD )); then
    return 0
  fi

  circuit_until=0
  if [[ -s "$circuit_file" ]]; then
    read -r circuit_until <"$circuit_file"
    is_uint "$circuit_until" || circuit_until=0
    if (( now < circuit_until )); then
      log ERROR "$service recovery circuit open until epoch $circuit_until; manual intervention may be required"
      return 0
    fi
    rm -f "$circuit_file"
  fi

  last_restart=0
  if [[ -s "$last_restart_file" ]]; then
    read -r last_restart <"$last_restart_file"
    is_uint "$last_restart" || last_restart=0
  fi
  if (( last_restart > 0 && now - last_restart < COOLDOWN_SECONDS )); then
    log WARN "$service restart suppressed by cooldown ($((COOLDOWN_SECONDS - (now - last_restart)))s remaining)"
    return 0
  fi

  cutoff=$((now - RETRY_WINDOW_SECONDS))
  touch "$attempts_file"
  local attempts_tmp="$attempts_file.tmp.$"
  awk -v cutoff="$cutoff" '$1 ~ /^[0-9]+$/ && $1 >= cutoff {print $1}' "$attempts_file" >"$attempts_tmp"
  mv -f "$attempts_tmp" "$attempts_file"
  attempts="$(wc -l <"$attempts_file")"
  if (( attempts >= MAX_RESTARTS )); then
    circuit_until=$((now + CIRCUIT_OPEN_SECONDS))
    printf '%s\n' "$circuit_until" >"$circuit_file"
    log ERROR "$service exceeded retry budget ($attempts/$MAX_RESTARTS in ${RETRY_WINDOW_SECONDS}s); circuit opened for ${CIRCUIT_OPEN_SECONDS}s"
    return 0
  fi

  printf '%s\n' "$now" >>"$attempts_file"
  printf '%s\n' "$now" >"$last_restart_file"
  log WARN "Restarting $service (attempt $((attempts + 1))/$MAX_RESTARTS in retry window)"
  if ! "$SYSTEMCTL_BIN" restart "$service"; then
    printf '0\n' >"$failures_file"
    log ERROR "$service restart command failed; cooldown and retry budget remain in force"
    return 0
  fi

  sleep "$VERIFY_DELAY_SECONDS"
  if service_healthy "$service"; then
    printf '0\n' >"$failures_file"
    log INFO "$service recovery verified successfully"
  else
    printf '0\n' >"$failures_file"
    log ERROR "$service remains unhealthy after restart; no restart loop will be attempted before cooldown"
  fi
}

main() {
  install -d -m 0700 "$STATE_DIR"
  [[ -d "$(dirname "$LOG_FILE")" ]] || fail "Log directory does not exist: $(dirname "$LOG_FILE")"
  touch "$LOG_FILE"
  chmod 0640 "$LOG_FILE"
  exec 9>"$LOCK_FILE"
  flock -n 9 || exit 0

  load_config
  validate_config

  local service
  for service in $MONITORED_SERVICES; do
    process_service "$service"
  done
}

main "$@"
