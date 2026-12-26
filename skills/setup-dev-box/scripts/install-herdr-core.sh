#!/usr/bin/env bash
# install-herdr-core.sh — 安裝 herdr-core (hc)
set -euo pipefail

TARGET_USER=""; HC_VERSION=""; INSTALL_DIR=""; VERBOSE=0
log() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*" >&2; }
err() { echo "[ERROR] $*" >&2; }
usage() {
  cat <<'EOF'
Usage: install-herdr-core.sh [--user USER] [--version VER] [--install-dir DIR]
EOF
}
while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) TARGET_USER="$2"; shift 2 ;;
    --version) HC_VERSION="$2"; shift 2 ;;
    --install-dir) INSTALL_DIR="$2"; shift 2 ;;
    -v|--verbose) VERBOSE=1; set -x; shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "unknown $1"; exit 2 ;;
  esac
done

[[ -z "$TARGET_USER" ]] && TARGET_USER="${SUDO_USER:-${USER:-$(whoami)}}"
if [[ "$(whoami)" != "$TARGET_USER" ]] && id "$TARGET_USER" &>/dev/null; then
  if command -v runuser &>/dev/null; then
    exec runuser -u "$TARGET_USER" -- bash "$0" --user "$TARGET_USER" ${HC_VERSION:+--version "$HC_VERSION"} ${INSTALL_DIR:+--install-dir "$INSTALL_DIR"}
  elif command -v sudo &>/dev/null; then
    exec sudo -u "$TARGET_USER" -E bash "$0" --user "$TARGET_USER" ${HC_VERSION:+--version "$HC_VERSION"} ${INSTALL_DIR:+--install-dir "$INSTALL_DIR"}
  else
    exec su "$TARGET_USER" -c "bash '$0' --user '$TARGET_USER'"
  fi
fi

TARGET_HOME=$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f6)
TARGET_HOME=${TARGET_HOME:-$HOME}
BIN_DIR=${INSTALL_DIR:-${HC_INSTALL_DIR:-$TARGET_HOME/.local/bin}}
log "user=$TARGET_USER bin=$BIN_DIR"

command -v curl &>/dev/null || { err "need curl"; exit 1; }
mkdir -p "$BIN_DIR"

export HC_INSTALL_DIR="$BIN_DIR"
[[ -n "$HC_VERSION" ]] && export HC_VERSION
curl -fsSL https://releases.herdr.dev/core/install.sh | sh || { err "install failed"; exit 1; }

[[ -x "$BIN_DIR/herdr-core" ]] || { err "not found $BIN_DIR/herdr-core"; exit 1; }
[[ -x "$BIN_DIR/hc" ]] || ln -sf herdr-core "$BIN_DIR/hc"
"$BIN_DIR/herdr-core" --version; "$BIN_DIR/hc" --version || true

# PATH fix for non-interactive ssh
if [[ -w /usr/local/bin || -w /usr/local ]] || sudo -n true 2>/dev/null || [[ "$(id -u)" -eq 0 ]]; then
  SUDO=""
  [[ -w /usr/local/bin ]] || SUDO="sudo"
  for name in herdr-core hc; do
    src="$BIN_DIR/$name"; dst="/usr/local/bin/$name"
    [[ -x "$src" ]] || continue
    if [[ -e "$dst" ]]; then
      [[ "$(readlink -f "$dst" 2>/dev/null)" == "$(readlink -f "$src")" ]] || warn "$dst exists, skip"
    else
      $SUDO ln -sf "$src" "$dst" 2>/dev/null || ln -sf "$src" "$dst" 2>/dev/null || true
    fi
  done
fi

PROFILE_D="/etc/profile.d/herdr-core.sh"
CONTENT="export PATH=\"$BIN_DIR:\$PATH\""
if [[ -w /etc/profile.d ]] || sudo -n true 2>/dev/null; then
  if [[ ! -f "$PROFILE_D" ]] || ! grep -qF "$BIN_DIR" "$PROFILE_D" 2>/dev/null; then
    if sudo -n true 2>/dev/null; then echo "$CONTENT" | sudo tee "$PROFILE_D" >/dev/null; sudo chmod 644 "$PROFILE_D" || true
    elif [[ -w /etc/profile.d ]]; then echo "$CONTENT" > "$PROFILE_D"; chmod 644 "$PROFILE_D" || true; fi
  fi
fi

add_rc() {
  local rc="$1"
  [[ -f "$rc" ]] || { touch "$rc"; chown "$TARGET_USER:$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")" "$rc" 2>/dev/null || true; }
  grep -qF "$BIN_DIR" "$rc" 2>/dev/null && return
  echo ""; echo "# herdr-core"; echo "export PATH=\"$BIN_DIR:\$PATH\"  # herdr-core" >> "$rc"
}
for rc in "$TARGET_HOME/.bashrc" "$TARGET_HOME/.profile" "$TARGET_HOME/.zshrc"; do
  [[ "$rc" == *".zshrc" && ! -f "$rc" && ! -x "$(command -v zsh 2>/dev/null || true)" ]] && continue
  add_rc "$rc" || true
done

log "verify"
hc --version 2>&1 || PATH="$BIN_DIR:$PATH" hc --version || true
env -i HOME="$TARGET_HOME" PATH="/usr/local/bin:/usr/bin:/bin:$BIN_DIR" bash -c 'hc --version' 2>&1 || warn "clean env check failed"
log "done: $BIN_DIR/herdr-core"
