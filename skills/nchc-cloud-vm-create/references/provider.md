# Zillaforge Provider — 速查

- Registry: https://registry.terraform.io/providers/Zillaforge/zillaforge/latest
- Source: https://github.com/Zillaforge/terraform-provider-zillaforge
- 版本：`0.0.3-alpha`（2026-12-21）

> `project` 可用 `project_sys_code`（易讀，建議優先）或 `project_id` (UUID)；其他 `*_id` 一律 UUID。

## Provider

```hcl
provider "zillaforge" {
  region           = "ai-cloud" # legacy | ai-cloud | ai-trust
  api_key          = var.zillaforge_api_key
  project_sys_code = "my-project-code" # 建議優先用 sys_code，易讀
  # project_id       = "550e8400-..."    # 或用 UUID，與 sys_code 二擇一
}
```

`project_sys_code` 易讀、建議優先；`project_id` 為 UUID 備用。兩者擇一，不可並存（`ZILLAFORGE_PROJECT_SYS_CODE` / `ZILLAFORGE_PROJECT_ID`）。

## zillaforge_server

- Required: `name` (1-255), `flavor_id` (UUID), `image_id` (UUID)
- Optional: `description`, `keypair` (**UUID，即 keypair_id，不可用 name**), `password`/`user_data` (自動 base64), `network_attachment`, `wait_for_active`/`wait_for_deleted`, `timeouts`
- ReadOnly: `id` (UUID), `ip_addresses`, `status`, `created_at`

`keypair` 雖叫 `keypair` 實為 `keypair_id`：`keypair = data.zillaforge_keypairs.available.keypairs[0].id`

### network_attachment

- Required: `network_id` (UUID)
- Optional: `primary`, `security_group_ids` (UUID[]), `floating_ip_id` (UUID), `ip_address`

### Data sources

`zillaforge_flavors` / `images` / `networks` / `security_groups` / `keypairs` / `floating_ips` — 可用 `name` 查，但寫入 resource 一律取 `id` (UUID)。

> 範例：`assets/sample-main.tf`
