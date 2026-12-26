# Zillaforge Provider — 速查（nchc-cloud-vm-create）

- Registry: https://registry.terraform.io/providers/Zillaforge/zillaforge/latest
- Source: https://github.com/Zillaforge/terraform-provider-zillaforge
- 最新版：`0.0.3-alpha`（2026-12-21）

## Provider

```hcl
provider "zillaforge" {
  region     = "ai-cloud" # legacy | ai-cloud | ai-trust，預設 legacy
  api_key    = var.zillaforge_api_key   # 或 ZILLAFORGE_API_KEY
  project_id = "12345"                  # 或 project_sys_code 二擇一
  # project_sys_code = "my-code"        # 或 ZILLAFORGE_PROJECT_SYS_CODE
  # api_endpoint / identity_endpoint 可覆蓋，預設由 region 導出
}
```

## zillaforge_server

- Required: `name` (1-255), `flavor_id`, `image_id`
- Optional: `description`, `keypair`, `password` (敏感，會自動 base64), `user_data` (cloud-init，自動 base64，64KB), `network_attachment`, `wait_for_active` (預設 true), `wait_for_deleted` (預設 true), `timeouts`
- ReadOnly: `id`, `ip_addresses`, `status` (`building`/`active`/`error`/`deleted`), `created_at`

### network_attachment

- Required: `network_id`
- Optional: `primary` (唯一), `security_group_ids`, `floating_ip_id`, `ip_address`
- ReadOnly: `floating_ip`

### Data sources

- `zillaforge_flavors`, `zillaforge_images`, `zillaforge_networks`, `zillaforge_security_groups`, `zillaforge_keypairs`, `zillaforge_networks`, `zillaforge_floating_ips`
- Resources: `zillaforge_server`, `zillaforge_keypair`, `zillaforge_security_group`, `zillaforge_floating_ip`

> 完整範例見 `assets/sample-main.tf`，官方完整範例見 https://raw.githubusercontent.com/Zillaforge/terraform-provider-zillaforge/main/docs/resources/server.md
