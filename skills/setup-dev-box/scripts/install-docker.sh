#!/usr/bin/env bash
# install-docker.sh — 安裝 Docker Engine
set -euo pipefail

TARGET_USER=""; SKIP_HELLO=0; VERBOSE=0
log() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*" >&2; }
err() { echo "[ERROR] $*" >&2; }

usage() {
  cat <<'EOF'
Usage: install-docker.sh [--user USER] [--skip-hello-world]
EOF
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) TARGET_USER="$2"; shift 2 ;;
    --skip-hello-world) SKIP_HELLO=1; shift ;;
    -v|--verbose) VERBOSE=1; set -x; shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "unknown $1"; exit 2 ;;
  esac
done

if [[ "$(id -u)" -ne 0 ]]; then
  exec sudo -E bash "$0" --user "${TARGET_USER:-}" $([[ $SKIP_HELLO -eq 1 ]] && echo --skip-hello-world) "$@"
fi

. /etc/os-release
OS_ID=${ID:-unknown}
OS_CODENAME=${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}
ARCH=$(dpkg --print-architecture 2>/dev/null || uname -m)
log "OS: $PRETTY_NAME arch=$ARCH"

if [[ -z "$TARGET_USER" ]]; then
  TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "${USER:-}")}"
  [[ "$TARGET_USER" == "root" || -z "$TARGET_USER" ]] && TARGET_USER=$(awk -F: '$3>=1000 && $3<60000 {print $1; exit}' /etc/passwd || true)
fi
log "user: ${TARGET_USER:-unknown}"

DOCKER_INSTALLED=0
if command -v docker &>/dev/null && { dpkg -l docker-ce 2>/dev/null | grep -q "^ii" || systemctl is-active --quiet docker 2>/dev/null; }; then
  log "docker exists: $(docker --version 2>&1 || true)"
  DOCKER_INSTALLED=1
fi

if [[ $DOCKER_INSTALLED -eq 0 ]]; then
  apt-get remove -y docker.io docker-compose docker-compose-v2 docker-doc docker-buildx podman-docker containerd runc 2>/dev/null || true
  apt-get update
  apt-get install -y ca-certificates curl gnupg
  if [[ ! -f /etc/apt/keyrings/docker.asc ]]; then
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "https://download.docker.com/linux/${OS_ID}/gpg" -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc
  fi
  EXPECTED="Types: deb
URIs: https://download.docker.com/linux/${OS_ID}
Suites: ${OS_CODENAME}
Components: stable
Architectures: ${ARCH}
Signed-By: /etc/apt/keyrings/docker.asc"
  if [[ ! -f /etc/apt/sources.list.d/docker.sources ]] || ! diff -q <(cat /etc/apt/sources.list.d/docker.sources) <(echo "$EXPECTED") &>/dev/null; then
    echo "$EXPECTED" > /etc/apt/sources.list.d/docker.sources
    apt-get update || {
      rm -f /etc/apt/sources.list.d/docker.sources
      echo "deb [arch=${ARCH} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${OS_ID} ${OS_CODENAME} stable" > /etc/apt/sources.list.d/docker.list
      apt-get update
    }
  fi
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  systemctl enable --now docker 2>/dev/null || true
else
  systemctl enable --now docker 2>/dev/null || true
fi

getent group docker &>/dev/null || groupadd docker
if [[ -n "${TARGET_USER:-}" && "$TARGET_USER" != "root" ]]; then
  if id "$TARGET_USER" &>/dev/null; then
    id -nG "$TARGET_USER" 2>/dev/null | grep -qw docker || usermod -aG docker "$TARGET_USER"
  fi
fi

docker --version || { err "docker failed"; exit 1; }
if [[ $SKIP_HELLO -eq 0 ]]; then
  docker run --rm hello-world 2>&1 | tail -5 || warn "hello-world failed"
fi
log "docker done, group needs re-login: sg docker -c 'docker ps'"
