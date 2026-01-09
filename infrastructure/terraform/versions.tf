# OpenTofu and Provider Version Constraints
# Oracle APEX Proxmox Infrastructure

terraform {
  # OpenTofu 1.6+ (compatible with Terraform 1.5.x syntax)
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "Telmate/proxmox"
      version = ">= 3.0.1-rc1"
    }

    null = {
      source  = "hashicorp/null"
      version = ">= 3.2.0"
    }

    local = {
      source  = "hashicorp/local"
      version = ">= 2.4.0"
    }

    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0.0"
    }
  }
}
