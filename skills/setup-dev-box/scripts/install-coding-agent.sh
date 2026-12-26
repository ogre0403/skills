#!/usr/bin/env bash
# install-coding-agent.sh — 安裝 coding-agent 容器
set -euo pipefail

TARGET_USER=""
REPO_URL="https://github.com/ogre0403/codeing-agent-devcontainer-template.git"
REPO_DIR=""
WORKSPACES_ROOT="/workspaces"
SKIP_BUILD=0; FORCE_BUILD=0; SKIP_RUN=0; VERBOSE=0

log()  { echo "[INFO] $*"; }
warn() { echo "[WARN] $*" >&2; }
err()  { echo "[ERROR] $*" >&2; }

usage() {
  cat <<'EOF'
Usage: install-coding-agent.sh [options]
  --user USER            目標帳號
  --repo-url URL         git repo
  --repo-dir DIR         clone 路徑
  --workspaces-root PATH workspaces 根目錄
  --skip-build           跳過 build
  --force-build          強制重建
  --skip-run             跳過啟動容器
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --user) TARGET_USER="$2"; shift 2 ;;
    --repo-url) REPO_URL="$2"; shift 2 ;;
    --repo-dir) REPO_DIR="$2"; shift 2 ;;
    --workspaces-root) WORKSPACES_ROOT="$2"; shift 2 ;;
    --skip-build) SKIP_BUILD=1; shift ;;
    --force-build) FORCE_BUILD=1; shift ;;
    --skip-run) SKIP_RUN=1; shift ;;
    -v|--verbose) VERBOSE=1; set -x; shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "unknown: $1"; usage; exit 2 ;;
  esac
done

if [[ -z "$TARGET_USER" ]]; then
  TARGET_USER="${SUDO_USER:-${USER:-$(whoami)}}"
fi
if [[ "$(whoami)" != "$TARGET_USER" ]] && id "$TARGET_USER" &>/dev/null; then
  if command -v runuser &>/dev/null; then
    exec runuser -u "$TARGET_USER" -- bash "$0" --user "$TARGET_USER" --repo-url "$REPO_URL" ${REPO_DIR:+--repo-dir "$REPO_DIR"} --workspaces-root "$WORKSPACES_ROOT" $([[ $SKIP_BUILD -eq 1 ]] && echo --skip-build) $([[ $FORCE_BUILD -eq 1 ]] && echo --force-build) $([[ $SKIP_RUN -eq 1 ]] && echo --skip-run)
  elif command -v sudo &>/dev/null; then
    exec sudo -u "$TARGET_USER" -E bash "$0" --user "$TARGET_USER" --repo-url "$REPO_URL" ${REPO_DIR:+--repo-dir "$REPO_DIR"} --workspaces-root "$WORKSPACES_ROOT" $([[ $SKIP_BUILD -eq 1 ]] && echo --skip-build) $([[ $FORCE_BUILD -eq 1 ]] && echo --force-build) $([[ $SKIP_RUN -eq 1 ]] && echo --skip-run)
  else
    exec su "$TARGET_USER" -c "bash '$0' --user '$TARGET_USER' --repo-url '$REPO_URL' --workspaces-root '$WORKSPACES_ROOT'"
  fi
fi

TARGET_HOME=$(getent passwd "$TARGET_USER" 2>/dev/null | cut -d: -f6)
TARGET_HOME=${TARGET_HOME:-$HOME}
REPO_DIR=${REPO_DIR:-$TARGET_HOME/codeing-agent-devcontainer-template}

log "user=$TARGET_USER home=$TARGET_HOME repo=$REPO_DIR"

for cmd in git docker make; do
  command -v "$cmd" &>/dev/null || { err "missing $cmd"; exit 1; }
done
docker ps &>/dev/null || { sudo -n docker ps &>/dev/null || { err "docker not ready"; exit 1; }; }

# Clone
if [[ -d "$REPO_DIR/.git" ]]; then
  git -C "$REPO_DIR" pull --ff-only 2>&1 || warn "git pull failed"
else
  [[ -e "$REPO_DIR" ]] && rm -rf "$REPO_DIR"
  git clone "$REPO_URL" "$REPO_DIR"
fi
chown -R "$TARGET_USER:$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")" "$REPO_DIR" 2>/dev/null || sudo chown -R "$TARGET_USER" "$REPO_DIR" 2>/dev/null || true

# Build
IMAGE_NAME="codeing-agent-devcontainer:standalone"
if [[ $SKIP_BUILD -eq 1 ]]; then
  log "skip build"
elif docker image inspect "$IMAGE_NAME" &>/dev/null && [[ $FORCE_BUILD -eq 0 ]]; then
  log "image exists, skip build"
else
  (cd "$REPO_DIR" && make build-coding-agent)
fi

# Install alias
if [[ "${SHELL:-}" == *"zsh"* ]]; then DETECTED_SHELL="zsh"
elif [[ "${SHELL:-}" == *"bash"* ]]; then DETECTED_SHELL="bash"
elif [[ -f "$TARGET_HOME/.zshrc" ]]; then DETECTED_SHELL="zsh"
else DETECTED_SHELL="bash"
fi
INSTALL_SCRIPT="$REPO_DIR/scripts/install-coding-agent.sh"
[[ -x "$INSTALL_SCRIPT" ]] || { err "not found $INSTALL_SCRIPT"; exit 1; }
if [[ "$(whoami)" == "$TARGET_USER" ]]; then
  bash "$INSTALL_SCRIPT" --shell "$DETECTED_SHELL"
else
  sudo -u "$TARGET_USER" bash "$INSTALL_SCRIPT" --shell "$DETECTED_SHELL"
fi
for sh in bash zsh; do
  [[ "$sh" == "$DETECTED_SHELL" ]] && continue
  [[ "$sh" == "zsh" && ! -f "$TARGET_HOME/.zshrc" && ! -x "$(command -v zsh 2>/dev/null || true)" ]] && continue
  RC_FILE="$TARGET_HOME/.${sh}rc"
  [[ "$sh" == "zsh" && -n "${ZDOTDIR:-}" ]] && RC_FILE="${ZDOTDIR}/.zshrc"
  grep -q "# >>> codeing-agent-devcontainer: coding-agent >>>" "$RC_FILE" 2>/dev/null && continue
  [[ -f "$RC_FILE" || "$sh" == "bash" ]] && bash "$INSTALL_SCRIPT" --shell "$sh" 2>&1 || true
done

# herdr.env — 單一位置 ~/.herdr.env，不放 /workspaces/.herdr
log "setup herdr.env"
SRC_HERDR_ENV="$REPO_DIR/scripts/herdr.env"
DST_HERDR_ENV="$TARGET_HOME/.herdr.env"
if [[ -f "$SRC_HERDR_ENV" ]]; then
  if [[ ! -f "$DST_HERDR_ENV" ]]; then
    cp "$SRC_HERDR_ENV" "$DST_HERDR_ENV"
    chown "$TARGET_USER:$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")" "$DST_HERDR_ENV" 2>/dev/null || true
  else
    while IFS= read -r line; do
      [[ "$line" =~ ^export[[:space:]]+([A-Za-z_][A-Za-z0-9_]*)= ]] || continue
      var="${BASH_REMATCH[1]}"
      grep -q "^export ${var}=" "$DST_HERDR_ENV" 2>/dev/null || echo "$line" >> "$DST_HERDR_ENV"
    done < "$SRC_HERDR_ENV"
  fi
  HERDR_LINE='[[ -f "$HOME/.herdr.env" ]] && source "$HOME/.herdr.env"'
  for rc in "$TARGET_HOME/.bashrc" "$TARGET_HOME/.zshrc"; do
    [[ "$rc" == *".zshrc" && ! -f "$rc" && ! -x "$(command -v zsh 2>/dev/null || true)" ]] && continue
    [[ -f "$rc" ]] || touch "$rc"
    grep -qF '.herdr.env' "$rc" 2>/dev/null || { echo ""; echo "# herdr.env"; echo "$HERDR_LINE  # herdr.env" >> "$rc"; }
  done
  # early load for non-interactive
  if ! grep -qF 'herdr.env for coding-agent (early load)' "$TARGET_HOME/.bashrc" 2>/dev/null; then
    sed -i '1i [[ -f "$HOME/.herdr.env" ]] && set -a && source "$HOME/.herdr.env" && set +a  # herdr.env for coding-agent (early load)' "$TARGET_HOME/.bashrc"
  fi
  if ! grep -qF 'coding-agent.bash.*early load' "$TARGET_HOME/.bashrc" 2>/dev/null; then
    EARLY='[[ -f "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash" ]] && source "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash"  # coding-agent for non-interactive (early load)'
    awk -v line="$EARLY" 'NR==2{print line} {print}' "$TARGET_HOME/.bashrc" > "$TARGET_HOME/.bashrc.tmp" && mv "$TARGET_HOME/.bashrc.tmp" "$TARGET_HOME/.bashrc"
    grep -qF 'coding-agent.bash' "$TARGET_HOME/.bashrc" 2>/dev/null || sed -i '2i [[ -f "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash" ]] && source "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash"  # coding-agent for non-interactive (early load)' "$TARGET_HOME/.bashrc"
  fi
  # BASH_ENV
  BASH_ENV_FILE="$TARGET_HOME/.bash_env"
  cat > "$BASH_ENV_FILE" <<'EOS'
[[ -f "$HOME/.herdr.env" ]] && set -a && source "$HOME/.herdr.env" && set +a
[[ -f "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash" ]] && source "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash"
EOS
  chown "$TARGET_USER:$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")" "$BASH_ENV_FILE" 2>/dev/null || true
  chmod 644 "$BASH_ENV_FILE" 2>/dev/null || true
  for rc in "$TARGET_HOME/.profile" "$TARGET_HOME/.bashrc"; do
    [[ -f "$rc" ]] || touch "$rc"
    grep -qF 'BASH_ENV' "$rc" 2>/dev/null || echo 'export BASH_ENV="$HOME/.bash_env"' >> "$rc"
  done
  # profile.d
  if [[ -w /etc/profile.d ]] || sudo -n true 2>/dev/null; then
    PROFILE_D="/etc/profile.d/herdr-env.sh"
    CONTENT='if [ -f "$HOME/.herdr.env" ]; then set -a; . "$HOME/.herdr.env"; set +a; fi'
    if [[ ! -f "$PROFILE_D" ]] || ! grep -qF 'herdr.env' "$PROFILE_D" 2>/dev/null; then
      if sudo -n true 2>/dev/null; then echo "$CONTENT" | sudo tee "$PROFILE_D" >/dev/null && sudo chmod 644 "$PROFILE_D" 2>/dev/null || true
      elif [[ -w /etc/profile.d ]]; then echo "$CONTENT" > "$PROFILE_D" && chmod 644 "$PROFILE_D" 2>/dev/null || true; fi
    fi
  fi
  # wrapper
  WRAPPER="/usr/local/bin/coding-agent"
  if [[ ! -x "$WRAPPER" ]] || ! grep -q "codeing-agent-devcontainer" "$WRAPPER" 2>/dev/null; then
    WC='#!/bin/bash
if [ -f "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash" ]; then source "$HOME/codeing-agent-devcontainer-template/scripts/coding-agent.bash"
elif [ -f "/home/ubuntu/codeing-agent-devcontainer-template/scripts/coding-agent.bash" ]; then source "/home/ubuntu/codeing-agent-devcontainer-template/scripts/coding-agent.bash"
fi
coding-agent "$@"'
    if sudo -n true 2>/dev/null; then echo "$WC" | sudo tee "$WRAPPER" >/dev/null && sudo chmod +x "$WRAPPER" 2>/dev/null || true
    elif [[ -w /usr/local/bin ]]; then echo "$WC" > "$WRAPPER" && chmod +x "$WRAPPER" 2>/dev/null || true; fi
  fi
  source "$DST_HERDR_ENV" 2>/dev/null || true
fi

# Load coding-agent function
RC_BASH="$TARGET_HOME/.bashrc"
if ! type coding-agent &>/dev/null; then
  set +u
  if [[ -f "$REPO_DIR/scripts/coding-agent.bash" ]]; then source "$REPO_DIR/scripts/coding-agent.bash" 2>/dev/null || true
  else source "$RC_BASH" 2>/dev/null || true; fi
  set -u
fi
if ! type coding-agent &>/dev/null; then
  set +u
  if [[ "$DETECTED_SHELL" == "zsh" ]]; then
    for src in "$REPO_DIR/scripts/coding-agent.zsh" "$REPO_DIR/scripts/devcontainer-aliases.zsh"; do [[ -f "$src" ]] && source "$src" 2>/dev/null || true; done
  else
    for src in "$REPO_DIR/scripts/coding-agent.bash" "$REPO_DIR/scripts/devcontainer-aliases.bash"; do [[ -f "$src" ]] && source "$src" 2>/dev/null || true; done
  fi
  set -u
fi
type coding-agent &>/dev/null || { err "coding-agent not found"; exit 1; }

# Create dirs
WORKSPACE_USER_DIR="$WORKSPACES_ROOT/$TARGET_USER"
HERDR_DIR="$WORKSPACES_ROOT/.herdr"
ensure_dir() {
  local dir="$1"
  [[ -d "$dir" ]] || mkdir -p "$dir" 2>/dev/null || sudo mkdir -p "$dir"
  local owner=$(stat -c %U "$dir" 2>/dev/null || stat -f %Su "$dir" 2>/dev/null || echo unknown)
  [[ "$owner" == "$TARGET_USER" ]] || chown "$TARGET_USER:$(id -gn "$TARGET_USER" 2>/dev/null || echo "$TARGET_USER")" "$dir" 2>/dev/null || sudo chown -R "$TARGET_USER" "$dir" 2>/dev/null || true
}
ensure_dir "$WORKSPACES_ROOT"
ensure_dir "$WORKSPACE_USER_DIR"
ensure_dir "$HERDR_DIR"

# Run
if [[ $SKIP_RUN -eq 1 ]]; then
  log "skip run"
else
  type coding-agent &>/dev/null || { source "$REPO_DIR/scripts/coding-agent.bash" 2>/dev/null || true; }
  EXISTING=$(docker ps --format "{{.Names}} {{.Mounts}}" 2>/dev/null | grep -F "$WORKSPACE_USER_DIR" | head -1 | awk '{print $1}' || true)
  if [[ -n "$EXISTING" ]]; then
    log "container exists: $EXISTING, skip"
  else
    log "run coding-agent in $WORKSPACE_USER_DIR"
    BEFORE=$(docker ps --format "{{.Names}}" 2>/dev/null | sort || true)
    (cd "$WORKSPACE_USER_DIR" && coding-agent --rw-volume ../.herdr 2>&1)
    AFTER=$(docker ps --format "{{.Names}}" 2>/dev/null | sort || true)
    NEW=$(comm -13 <(echo "$BEFORE") <(echo "$AFTER") | head -1 || true)
    [[ -n "$NEW" ]] && log "started $NEW" || docker ps --format "table {{.Names}}\t{{.Status}}" | head -20 || true
  fi
fi

log "done: $REPO_DIR image=$IMAGE_NAME workspaces=$WORKSPACE_USER_DIR $HERDR_DIR"
