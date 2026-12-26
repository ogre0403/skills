# discover：查 flavors/images/networks/keypairs/security_groups（回傳 id 為 UUID）
variable "zillaforge_api_key" {
  type      = string
  sensitive = true
}
variable "project_id" {
  type    = string
  default = null
}
variable "project_sys_code" {
  type    = string
  default = null
}
variable "region" {
  type    = string
  default = "ai-cloud"
}
provider "zillaforge" {
  region           = var.region
  api_key          = var.zillaforge_api_key
  project_id       = var.project_id
  project_sys_code = var.project_sys_code
}
data "zillaforge_flavors" "available" {}
data "zillaforge_images" "available" {}
data "zillaforge_networks" "available" {}
data "zillaforge_keypairs" "available" {}
data "zillaforge_security_groups" "available" {}
output "flavors" { value = data.zillaforge_flavors.available.flavors }
output "images" { value = data.zillaforge_images.available.images }
output "networks" { value = data.zillaforge_networks.available.networks }
output "keypairs" { value = data.zillaforge_keypairs.available.keypairs }
output "security_groups" { value = data.zillaforge_security_groups.available.security_groups }
