#!/usr/bin/env bash
# Lightweight integration tests for the recovery engine using mocked system services.
set -Eeuo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MONITOR="$ROOT_DIR/scripts/health-monitor.sh"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

mkdir -p "$TMP_DIR/bin"
cat >"$TMP_DIR/bin/date" <<'DATE'
#!/usr/bin/env bash
if [[ "$1" == "+%s" ]]; then
  printf '%s\n' "${MOCK_EPOCH:-1700000000}"
elif [[ "$1" == "--iso-8601=seconds" ]]; then
  printf '2026-12-02T00:00:00+00:00\n'
else
  /usr/bin/date "$@"
fi
DATE
cat >"$TMP_DIR/bin/systemctl" <<'SYSTEMCTL'
#!/usr/bin/env bash
case "$1" in
  is-active)
    [[ -f "$FAKE_SERVICE_UP" ]]
    ;;
  restart)
    printf '%s\n' "$2" >>"$FAKE_RESTARTS"
    if [[ "${FAKE_RESTART_FAIL:-0}" == 0 ]]; then
      touch "$FAKE_SERVICE_UP"
      exit 0
    fi
    exit 1
    ;;
  *) exit 2 ;;
esac
SYSTEMCTL
cat >"$TMP_DIR/bin/curl" <<'CURL'
#!/usr/bin/env bash
[[ "${FAKE_CURL_FAIL:-0}" == 0 ]]
CURL
cat >"$TMP_DIR/bin/sleep" <<'SLEEP'
#!/usr/bin/env bash
exit 0
SLEEP
cat >"$TMP_DIR/bin/logger" <<'LOGGER'
#!/usr/bin/env bash
exit 0
LOGGER
chmod +x "$TMP_DIR/bin/"*

export PATH="$TMP_DIR/bin:$PATH"
export SYSTEMCTL_BIN=systemctl CURL_BIN=curl

assert_contains() {
  local file="$1" expected="$2"
  grep -Fq "$expected" "$file" || {
    printf 'Expected to find "%s" in %s\n' "$expected" "$file" >&2
    cat "$file" >&2
    exit 1
  }
}

# Scenario 1: consecutive failures trigger one restart and verify recovery.
SCENARIO1="$TMP_DIR/scenario1"
mkdir -p "$SCENARIO1/state"
cat >"$SCENARIO1/config" <<'CONFIG'
MONITORED_SERVICES=nginx
FAILURE_THRESHOLD=2
MAX_RESTARTS=3
RETRY_WINDOW_SECONDS=600
COOLDOWN_SECONDS=30
CIRCUIT_OPEN_SECONDS=60
VERIFY_DELAY_SECONDS=0
NGINX_HEALTH_URL=http://127.0.0.1/health
CONFIG
export FAKE_SERVICE_UP="$SCENARIO1/service-up"
export FAKE_RESTARTS="$SCENARIO1/restarts"
export SELFHEAL_CONFIG="$SCENARIO1/config"
export SELFHEAL_STATE_DIR="$SCENARIO1/state"
export SELFHEAL_LOG_FILE="$SCENARIO1/recovery.log"
export SELFHEAL_LOCK_FILE="$SCENARIO1/monitor.lock"
export MOCK_EPOCH=1700000000
bash "$MONITOR"
[[ ! -s "$FAKE_RESTARTS" ]] || { echo "Restart occurred before failure threshold" >&2; exit 1; }
bash "$MONITOR"
[[ "$(wc -l <"$FAKE_RESTARTS")" -eq 1 ]] || { echo "Expected exactly one restart" >&2; exit 1; }
assert_contains "$SELFHEAL_LOG_FILE" "nginx recovery verified successfully"

# Scenario 2: a failed restart consumes the retry budget and opens the circuit.
SCENARIO2="$TMP_DIR/scenario2"
mkdir -p "$SCENARIO2/state"
cat >"$SCENARIO2/config" <<'CONFIG'
MONITORED_SERVICES=nginx
FAILURE_THRESHOLD=1
MAX_RESTARTS=1
RETRY_WINDOW_SECONDS=600
COOLDOWN_SECONDS=30
CIRCUIT_OPEN_SECONDS=60
VERIFY_DELAY_SECONDS=0
NGINX_HEALTH_URL=http://127.0.0.1/health
CONFIG
export FAKE_SERVICE_UP="$SCENARIO2/service-up"
export FAKE_RESTARTS="$SCENARIO2/restarts"
export FAKE_RESTART_FAIL=1
export SELFHEAL_CONFIG="$SCENARIO2/config"
export SELFHEAL_STATE_DIR="$SCENARIO2/state"
export SELFHEAL_LOG_FILE="$SCENARIO2/recovery.log"
export SELFHEAL_LOCK_FILE="$SCENARIO2/monitor.lock"
export MOCK_EPOCH=1700000000
bash "$MONITOR"
export MOCK_EPOCH=1700000031
bash "$MONITOR"
bash "$MONITOR"
[[ "$(wc -l <"$FAKE_RESTARTS")" -eq 1 ]] || { echo "Circuit breaker did not stop repeated restart attempts" >&2; exit 1; }
assert_contains "$SELFHEAL_LOG_FILE" "circuit opened"
assert_contains "$SELFHEAL_LOG_FILE" "circuit open until"

printf 'Recovery engine tests passed.\n'
