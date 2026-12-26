---
name: setup-dev-box
description: Connect to a remote host via SSH to prepare a dev environment. Use when user wants to provision a remote dev box, install Docker/herdr-core, and set up the coding-agent container with workspaces.
---

# setup-dev-box

連到遠端主機準備開發環境：**連線與 sudo 驗證 → 安裝 Docker / herdr-core → 安裝 coding-agent 容器**。腳本皆為冪等，可重複執行。

## When to use

- 準備遠端開發機 / 初始化新 VM
- 安裝 Docker、herdr-core、coding-agent 容器

## Prerequisites

```bash
command -v ssh && command -v scp
```

遠端主機：Ubuntu 22.04/24.04 或 Debian 12，開放 SSH。

## Required inputs

| 欄位 | 說明 | 必填 |
|------|------|------|
| `host` | 遠端 IP / FQDN | 是 |
| `ssh_user` | 登入帳號 | 是 |
| `ssh_port` | SSH port，預設 22 | 否 |
| `ssh_key` | 私鑰路徑，未給則走預設 config/agent | 否 |
| `sudo_password` | 需密碼的 sudo 才問 | 條件 |

```bash
SSH_HOST="203.0.113.10"
SSH_USER="ubuntu"
SSH_PORT="${SSH_PORT:-22}"
SSH_OPTS="-p $SSH_PORT -o ConnectTimeout=10 -o StrictHostKeyChecking=accept-new"
```

## Workflow 1：連線與 sudo 驗證

### 1. 驗證免密碼登入

```bash
bash skills/setup-dev-box/scripts/verify-connection.sh --host "$SSH_HOST" --user "$SSH_USER" --port "$SSH_PORT"
bash skills/setup-dev-box/scripts/verify-connection.sh --host "$SSH_HOST" --user "$SSH_USER" --port "$SSH_PORT" --key "$SSH_KEY"
```

失敗依提示修正 `authorized_keys` / 私鑰權限後重試。

### 2. 檢查 sudo

```bash
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "sudo -n true; echo \$?; sudo -l 2>&1 | head -20"
```

- `0` → NOPASSWD 通過
- 需密碼 → 下一步
- 無權限 → 請管理員授權

### 3. 驗證 sudo 密碼（僅需密碼時）

```bash
printf '%s' "$SUDO_PASS" | ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "sudo -S -p '' whoami"
```

## Workflow 2：安裝 Docker / herdr-core

### Docker

```bash
scp -P "$SSH_PORT" skills/setup-dev-box/scripts/install-docker.sh "$SSH_USER@$SSH_HOST:/tmp/"
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "sudo /tmp/install-docker.sh --user $SSH_USER"
```

加入 `docker` group 後需重登：`sg docker -c 'docker ps'`。

### herdr-core

> `herdr-core`（`hc`）非 `herdr`，官網安裝：`curl -fsSL https://releases.herdr.dev/core/install.sh | sh`

```bash
scp -P "$SSH_PORT" skills/setup-dev-box/scripts/install-herdr-core.sh "$SSH_USER@$SSH_HOST:/tmp/"
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "/tmp/install-herdr-core.sh --user $SSH_USER"
```

驗證：`ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "hc --version; herdr-core --version"`

## Workflow 3：安裝 coding-agent 容器

依賴 Docker 已可用。專案：https://github.com/ogre0403/codeing-agent-devcontainer-template.git

```bash
scp -P "$SSH_PORT" skills/setup-dev-box/scripts/install-coding-agent.sh "$SSH_USER@$SSH_HOST:/tmp/"
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "/tmp/install-coding-agent.sh --user $SSH_USER"
# 選項：--skip-build --force-build --skip-run
```

腳本步驟：

1. Clone / pull `~/codeing-agent-devcontainer-template`
2. Build `codeing-agent-devcontainer:standalone`（已存在跳過）
3. 安裝 `coding-agent` function 至 `~/.bashrc` / `~/.zshrc`
4. 處理 `~/.herdr.env`（單一位置，不放到 `/workspaces/.herdr`）：複製範本並設定 shell 自動載入，`coding-agent` 以 `docker -e` 轉發 env 至容器
5. 建立 `/workspaces/<user>` 與 `/workspaces/.herdr`（後者為共享 volume，非 env 存放處）
6. 啟動 `coding-agent --rw-volume ../.herdr`

後續設定：編輯 `~/.herdr.env` 填 `AZURE_OPENAI_API_KEY` 等，`source ~/.herdr.env` 或重啟容器生效：

```bash
docker stop <container> && coding-agent --rw-volume ../.herdr
```

驗證：

```bash
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "bash -c 'type coding-agent; env | grep NCHC'"
ssh $SSH_OPTS "$SSH_USER@$SSH_HOST" "docker ps --format '{{.Names}} {{.Mounts}}' | head"
```

## Security notes

- `sudo_password` / `ssh_key` 僅放記憶體或暫存檔，不寫入專案。
- 安裝會寫入 `~/.local/bin`、`/usr/local/bin`、`~/.bashrc`、`/workspaces`，需使用者確認。

## Scripts

| 腳本 | 用途 | 執行身份 |
|------|------|----------|
| `verify-connection.sh` | 驗證 SSH 免密碼 | 本地 |
| `install-docker.sh` | 安裝 Docker Engine | 遠端 sudo |
| `install-herdr-core.sh` | 安裝 herdr-core (`hc`) | 遠端一般使用者 |
| `install-coding-agent.sh` | 安裝 coding-agent 容器 | 遠端一般使用者 |

## References

- Docker：https://docs.docker.com/engine/install/ubuntu/
- herdr-core：https://github.com/herdrdev/herdr-core
- coding-agent：https://github.com/ogre0403/codeing-agent-devcontainer-template.git
