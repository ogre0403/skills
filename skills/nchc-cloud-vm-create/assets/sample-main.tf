# NCHC VM — sample for nchc-cloud-vm-create
# project 建議用 sys_code（易讀），其他資源一律 UUID；keypair 欄位實為 keypair_id (UUID)

terraform {
  required_version = ">= 1.0"
  required_providers {
    zillaforge = {
      source = "Zillaforge/zillaforge"
    }
  }
}

variable "zillaforge_api_key" {
  type      = string
  sensitive = true
}

variable "project_id" {
  type        = string
  default     = null
  description = "UUID；與 project_sys_code 二擇一，建議優先用 sys_code"
}

variable "project_sys_code" {
  type        = string
  default     = null
  description = "易讀代號；與 project_id 二擇一，建議優先用此欄位"
}

variable "region" {
  type    = string
  default = "ai-cloud"
  validation {
    condition     = contains(["legacy", "ai-cloud", "ai-trust"], var.region)
    error_message = "region must be legacy, ai-cloud or ai-trust."
  }
}

provider "zillaforge" {
  region           = var.region
  api_key          = var.zillaforge_api_key
  project_id       = var.project_id
  project_sys_code = var.project_sys_code
}

data "zillaforge_flavors" "available" {}
data "zillaforge_images" "ubuntu" { name = "Ubuntu 22.04 LTS" }
data "zillaforge_networks" "default" { name = "default" }
data "zillaforge_security_groups" "default" { name = "default" }

resource "zillaforge_server" "demo" {
  name      = "nchc-vm-demo-01"
  flavor_id = data.zillaforge_flavors.available.flavors[0].id # UUID
  image_id  = data.zillaforge_images.ubuntu.images[0].id      # UUID
  # keypair = data.zillaforge_keypairs.available.keypairs[0].id # UUID（此欄位即 keypair_id，不可用 name）
  # description / user_data / password / wait_for_active

  network_attachment {
    network_id         = data.zillaforge_networks.default.networks[0].id # UUID
    primary            = true
    security_group_ids = [data.zillaforge_security_groups.default.security_groups[0].id] # UUID
    # floating_ip_id = zillaforge_floating_ip.example.id # UUID
  }
  timeouts {
    create = "10m"
    delete = "10m"
  }
}

output "server_id" { value = zillaforge_server.demo.id }
output "server_ips" { value = zillaforge_server.demo.ip_addresses }
output "server_status" { value = zillaforge_server.demo.status }
