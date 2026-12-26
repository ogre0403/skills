---
name: nchc-cloud-vm-create
description: Create NCHC Cloud VM via Terraform + Zillaforge provider. Use when user wants to provision, manage or automate VM instances on NCHC Cloud using IaC.
---

# nchc-cloud-vm-create

透過 Terraform + [Zillaforge provider](https://registry.terraform.io/providers/Zillaforge/zillaforge/latest) 在 NCHC Cloud 建立 VM。

## When to use

- 在 NCHC / ai-cloud 上開 VM / 建主機
- 將 VM 改為 Terraform IaC 管理、`plan`/`apply`/`destroy`

## Prerequisites

- `terraform` 必備：`command -v terraform && terraform version`，缺則引導安裝後重試。
- `region` / `api_key` / `project`（`project_id` 或 `project_sys_code`）**必須提問取得**（除非使用者已提供或確認可用環境變數）。

## 參數與原則

- `region`: `legacy` | `ai-cloud` | `ai-trust`，預設 `legacy`（未指定建議 `ai-cloud`）
- `api_key`: Zillaforge JWT，敏感值走環境變數 `ZILLAFORGE_API_KEY`，勿貼公開頻道
- `project`：可用 `project_id` (UUID) 或 `project_sys_code`（易讀，**建議優先用 sys_code**）；二擇一
- **UUID 原則**：除 `project` 外，`flavor_id`/`image_id`/`network_id`/`security_group_ids`/`floating_ip_id`/`keypair(=keypair_id)` 全部填 UUID。文件不清或同時支援 `id`/`name` 時一律取 `id`（UUID）。

## Workflow

1. **檢查 terraform**：`terraform version`
2. **取 3 參數**：`question` 問 `region`/`api_key`/`project`（`project_id` 或 `project_sys_code`，建議優先問 `project_sys_code`），僅放 `$TMPDIR` 環境變數/`tfvars`，勿寫入專案。
3. **建暫存目錄**：`TMPDIR=$(mktemp -d -t nchc-vm-XXXXXX)`，**禁止**在專案內產生 `*.tf`/`tfvars`/`.terraform`/`tfstate*`。
4. **Discover 可選資源**：`$TMPDIR/discover.tf`（見 `assets/discover.tf`）含 `zillaforge_flavors`/`images`/`networks`/`keypairs`/`security_groups`，執行 `terraform init && terraform apply -auto-approve && terraform output -json`，整理成表格（`id`(UUID)/`name`/規格）用 `question` 讓使用者選 `flavor`/`image`/`network`/`keypair`(可跳過)。`keypair` 必須取 `id`（UUID），欄位雖叫 `keypair` 實為 `keypair_id`，填 name 會失敗。
5. **產生 `main.tf`**：複製 `assets/sample-main.tf` → `$TMPDIR/main.tf`，填入上步選的 UUID（`flavor_id`/`image_id`/`network_id`/`keypair`/`security_group_ids`/`floating_ip_id`），衝突先 `rm $TMPDIR/discover.tf`。
6. **預覽**：`cd $TMPDIR && terraform init && terraform plan`，摘要後確認才 `apply`。
7. **建立**：`terraform apply`（預設 `wait_for_active=true`）。
8. **驗證**：`terraform output`/`show` 取 `id`/`ip_addresses`/`status`，告知 `$TMPDIR` 路徑；後續 `destroy` 在同目錄執行。暫存含敏感值，用後 `rm -rf $TMPDIR`，勿 commit。

## References

- `assets/sample-main.tf` — 可跑範例（已全 UUID，含 `project_id` 格式檢查與 `keypair` 正確用法）
- `references/provider.md` — 欄位速查
