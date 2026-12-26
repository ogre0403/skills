# 用於步驟 4：查詢可選 image/flavor/network/keypair 供使用者選擇
# 複製此檔到 $TMPDIR/discover.tf 後執行 terraform init/apply 取得列表
# 參數由環境變數或 tfvars 提供，不要寫死

variable "zillaforge_api_key" {
  type      = string
  sensitive = true
}

variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "ai-cloud"
}

provider "zillaforge" {
  region     = var.region
  api_key    = var.zillaforge_api_key
  project_id = var.project_id
}

data "zillaforge_flavors" "available" {}
data "zillaforge_images" "available" {}
data "zillaforge_networks" "available" {}
data "zillaforge_keypairs" "available" {}
data "zillaforge_security_groups" "available" {}

output "flavors" {
  value = data.zillaforge_flavors.available.flavors
}

output "images" {
  value = data.zillaforge_images.available.images
}

output "networks" {
  value = data.zillaforge_networks.available.networks
}

output "keypairs" {
  value = data.zillaforge_keypairs.available.keypairs
}

output "security_groups" {
  value = data.zillaforge_security_groups.available.security_groups
}
