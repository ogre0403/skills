#!/usr/bin/env bash
# verify-connection.sh — 驗證 SSH 免密碼
set -euo pipefail

HOST=""; USER_NAME=""; PORT="22"; KEY=""; TIMEOUT="10"; VERBOSE=0
log() { echo "[INFO] $*"; }
err() { echo "[ERROR] $*" >&2; }

usage() {
  cat <<'EOF'
Usage: verify-connection.sh --host HOST --user USER [options]
  --port PORT --key PATH --timeout SECS --verbose
EOF
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    -H|--host) HOST="$2"; shift 2 ;;
    -u|--user) USER_NAME="$2"; shift 2 ;;
    -p|--port) PORT="$2"; shift 2 ;;
    -i|--key) KEY="$2"; shift 2 ;;
    --timeout) TIMEOUT="$2"; shift 2 ;;
    -v|--verbose) VERBOSE=1; shift ;;
    -h|--help) usage; exit 0 ;;
    --) shift; break ;;
    -*) err "unknown $1"; exit 2 ;;
    *) err "unknown $1"; exit 2 ;;
  esac
done

[[ -z "$HOST" || -z "$USER_NAME" ]] && { err "need --host and --user"; usage; exit 2; }
command -v ssh &>/dev/null || { err "need ssh"; exit 1; }
[[ -n "$KEY" && ! -f "$KEY" ]] && { err "key not found: $KEY"; exit 2; }

SSH_OPTS=(-p "$PORT" -o ConnectTimeout="$TIMEOUT" -o BatchMode=yes -o PasswordAuthentication=no -o StrictHostKeyChecking=accept-new -o LogLevel=ERROR)
[[ "$VERBOSE" -eq 1 ]] && SSH_OPTS+=(-vvv)
[[ -n "$KEY" ]] && SSH_OPTS+=(-i "$KEY")

TARGET="${USER_NAME}@${HOST}"
REMOTE='echo __OK__; whoami; hostname; cat /etc/os-release 2>/dev/null | head -3; id'

log "check $TARGET:$PORT"
set +e
OUTPUT=$(ssh "${SSH_OPTS[@]}" "$TARGET" "$REMOTE" 2>&1)
RET=$?
set -e

if [[ $RET -eq 0 ]] && echo "$OUTPUT" | grep -q "__OK__"; then
  log "ok"
  echo "$OUTPUT" | tail -10
  exit 0
fi

err "fail (exit $RET)"
echo "$OUTPUT"
echo ""
if echo "$OUTPUT" | grep -qi "Permission denied"; then
  echo "fix: ssh-copy-id -i \${KEY}.pub -p $PORT $TARGET"
elif echo "$OUTPUT" | grep -qi "Connection timed out\|refused"; then
  echo "fix: check host/port/firewall"
elif echo "$OUTPUT" | grep -qi "Host key verification failed"; then
  echo "fix: ssh-keygen -R $HOST"
fi
exit 3
