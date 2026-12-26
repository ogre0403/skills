---
name: nchc-cloud-vm-create
description: Create NCHC Cloud VM via Terraform + Zillaforge provider. Use when user wants to provision, manage or automate VM instances on NCHC Cloud using IaC.
---

# nchc-cloud-vm-create

透過 Terraform 與 [Zillaforge provider](https://registry.terraform.io/providers/Zillaforge/zillaforge/latest) 在 NCHC Cloud 建立/管理 VM。Skill 會強制檢查 `terraform` CLI，並在建立前以詢問方式取得 `region`、`api key`、`project id`。

## When to use

- 使用者說「在 NCHC / ai-cloud 上開 VM / 建主機」
- 要把 VM 改成 Terraform IaC 管理
- 要 `plan` / `apply` / `destroy` 既有 VM

## Prerequisites

- **terraform CLI 必備** — 執行前先檢查：
  ```bash
  command -v terraform && terraform version
  ```
  若未安裝，停止並引導使用者安裝（https://developer.hashicorp.com/terraform/downloads），不要繼續。
- 不要假設 `region` / `api_key` / `project_id` 已存在。**必須透過提問取得**（除非使用者已在對話中明確提供或環境變數已有且使用者確認可使用）。

## Required inputs（建立前必詢問）

透過 `question` 工具以填空方式詢問（可批次問一次）：

1. `region` — 支援 `legacy` / `ai-cloud` / `ai-trust`，預設 `legacy`（若使用者未指定，詢問並建議 `ai-cloud`）
2. `api_key` — Zillaforge JWT API key（敏感，提醒勿貼在公開頻道，建議用 `ZILLAFORGE_API_KEY`）
3. `project_id` — 專案 ID（數字或 UUID）。若使用者提供的是 `project_sys_code` 也接受（兩者擇一）

> 取得後才能寫 `provider "zillaforge"` 並執行後續步驟。若使用者已提供部分，僅問缺的。

## Sample

完整可執行的範例在 `assets/sample-main.tf`（相對路徑，以 `SKILL.md` 為基準）。直接複製修改即可：

- Provider 設定範例
- Data sources：`zillaforge_flavors`、`zillaforge_images`、`zillaforge_networks`、`zillaforge_security_groups`
- Resource：`zillaforge_server`（含 `network_attachment`）

更多 provider 說明見 `references/provider.md`。

## Workflow

1. **檢查 terraform**：`terraform version`，缺失則引導安裝後重試。
2. **取得 3 參數**：用 `question` 詢問 `region` / `api_key` / `project_id`（若缺）。記錄答案，**不要寫入專案目錄**；僅在暫存目錄內以環境變數或 `terraform.tfvars` 方式使用，結束後可刪除。
3. **準備暫存工作目錄（不要留在專案內）**：建立系統暫存目錄並在其中操作，例如：
   ```bash
   TMPDIR=$(mktemp -d -t nchc-vm-XXXXXX)
   echo $TMPDIR
   ```
   或在專案外用 `/tmp/opencode/nchc-vm-<timestamp>/`。**禁止**在專案根目錄產生 `*.tf` / `*.tfvars` / `.terraform/` / `terraform.tfstate*`。
4. **查詢可選資源並讓使用者選擇**：在 `$TMPDIR` 內建立臨時的 `discover.tf`（可參考 `assets/discover.tf`），內容包含 provider + 以下 data sources：
   ```hcl
   data "zillaforge_flavors" "available" {}
   data "zillaforge_images" "available" {}
   data "zillaforge_networks" "available" {}
   data "zillaforge_keypairs" "available" {}
   # 可選： data "zillaforge_security_groups" "available" {}
   ```
   然後執行：
   ```bash
   cd $TMPDIR && terraform init && terraform apply -auto-approve
   terraform output -json
   ```
   將 `flavors` / `images` / `networks` / `keypairs` 列表整理成人可讀表格（顯示 `id`、`name`、規格如 vCPU/RAM/disk、OS 版本等），再用 `question` 工具讓使用者擇一（可分 4 次或一次批次提問）：
   - 要用哪個 `flavor`（規格）
   - 要用哪個 `image`
   - 要用哪個 `network`
   - 要用哪個 `keypair`（可選，允許跳過）
   > 未取得使用者選擇前，**不可**進入建立步驟；也不要自行猜預設值。
5. **產生最終 `main.tf`**：依使用者選擇，從 `assets/sample-main.tf` 複製為 `$TMPDIR/main.tf` 並替換：
   - `flavor_id`、`image_id`、`network_id`、`keypair`（若有選）
   - `name`、`description`、`security_group_ids`、`user_data`、`password`、`floating_ip_id`、`wait_for_active` 等可選欄位仍可詢問後填入
   - 若 `discover.tf` 與最終 `main.tf` 有衝突，先 `rm $TMPDIR/discover.tf` 再寫入 `main.tf`
6. **初始化與預覽（在暫存目錄內）**：
   ```bash
   cd $TMPDIR
   terraform init
   terraform plan -var="zillaforge_api_key=$ZILLAFORGE_API_KEY" ...
   # 或使用 $TMPDIR/terraform.tfvars / 環境變數 ZILLAFORGE_API_KEY, ZILLAFORGE_PROJECT_ID, ZILLAFORGE_REGION
   ```
   把 `plan` 結果摘要給使用者確認後才 `apply`。
7. **建立（在暫存目錄內）**：
   ```bash
   cd $TMPDIR && terraform apply
   ```
   預設 `wait_for_active=true` 會等到 `active`；批次建立可 `false`。
8. **驗證與清理**：在暫存目錄內 `terraform output` / `terraform show`，輸出 `id`、`ip_addresses`、`status`。告知使用者暫存目錄路徑（如 `$TMPDIR`），提醒後續如需銷毀在同一暫存目錄執行 `terraform destroy`，或手動刪除暫存目錄。**不要**將暫存目錄內容搬回專案。

## Security notes

- 暫存目錄內的 `api_key` / `password` / `terraform.tfvars` 皆為一次性，用後建議 `rm -rf $TMPDIR` 或在任務結束後清理；絕不 commit 到專案。
- `password` / `user_data` 會在建立後不回寫 state，`import` 後需 `ignore_changes` 或移除。

## References

- `assets/sample-main.tf` — 最小可跑範例（本 skill 優先使用）
- `references/provider.md` — provider 與 `zillaforge_server` 欄位速查
