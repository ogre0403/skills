# NCHC Cloud VM — minimal sample for nchc-cloud-vm-create skill
# Source: https://registry.terraform.io/providers/Zillaforge/zillaforge/latest
# Usage:
#   terraform init
#   terraform plan -var="zillaforge_api_key=..." -var="project_id=..."
#   terraform apply
#
# Or via env: ZILLAFORGE_API_KEY, ZILLAFORGE_PROJECT_ID, ZILLAFORGE_REGION

terraform {
  required_version = ">= 1.0"
  required_providers {
    zillaforge = {
      source  = "Zillaforge/zillaforge"
      # 建議鎖版： version = "~> 0.0.3"
    }
  }
}

variable "zillaforge_api_key" {
  type        = string
  sensitive   = true
  description = "Zillaforge API key (JWT). Prefer ZILLAFORGE_API_KEY env."
}

variable "project_id" {
  type        = string
  description = "Zillaforge project_id (numeric/UUID) or set ZILLAFORGE_PROJECT_ID env"
}

variable "region" {
  type        = string
  default     = "ai-cloud"
  description = "legacy | ai-cloud | ai-trust"
  validation {
    condition     = contains(["legacy", "ai-cloud", "ai-trust"], var.region)
    error_message = "region must be legacy, ai-cloud or ai-trust."
  }
}

provider "zillaforge" {
  region     = var.region
  api_key    = var.zillaforge_api_key
  project_id = var.project_id
  # 若用 project_sys_code 改為：
  # project_sys_code = var.project_sys_code
}

# --- Data sources: pick available flavor/image/network/sg ---
data "zillaforge_flavors" "available" {}

data "zillaforge_images" "ubuntu" {
  # 依環境實際名稱調整，例如 "Ubuntu 22.04 LTS"
  name = "Ubuntu 22.04 LTS"
}

data "zillaforge_networks" "default" {
  name = "default"
}

data "zillaforge_security_groups" "default" {
  name = "default"
}

# --- Resource: VM ---
resource "zillaforge_server" "demo" {
  name      = "nchc-vm-demo-01"
  flavor_id = data.zillaforge_flavors.available.flavors[0].id
  image_id  = data.zillaforge_images.ubuntu.images[0].id
  # 可選： description, keypair, user_data, password, wait_for_active
  # description = "Demo VM created by nchc-cloud-vm-create skill"

  network_attachment {
    network_id         = data.zillaforge_networks.default.networks[0].id
    primary            = true
    security_group_ids = [data.zillaforge_security_groups.default.security_groups[0].id]
    # 固定 IP: ip_address = "192.168.0.100"
    # 浮動 IP: floating_ip_id = zillaforge_floating_ip.example.id
  }

  timeouts {
    create = "10m"
    delete = "10m"
  }
}

output "server_id" {
  value = zillaforge_server.demo.id
}

output "server_ips" {
  value = zillaforge_server.demo.ip_addresses
}

output "server_status" {
  value = zillaforge_server.demo.status
}
