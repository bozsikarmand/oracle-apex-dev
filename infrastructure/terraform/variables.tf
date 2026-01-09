# Terraform Variables for Oracle APEX Proxmox Infrastructure
#
# Copy terraform.tfvars.example to terraform.tfvars and fill in your values.
# NEVER commit terraform.tfvars to version control!

#------------------------------------------------------------------------------
# PROXMOX CONFIGURATION
#------------------------------------------------------------------------------
variable "proxmox_api_url" {
  description = "Proxmox VE API URL (e.g., https://proxmox.local:8006/api2/json)"
  type        = string
}

variable "proxmox_api_token_id" {
  description = "Proxmox API Token ID (format: user@realm!token-name)"
  type        = string
  sensitive   = true
}

variable "proxmox_api_token_secret" {
  description = "Proxmox API Token Secret"
  type        = string
  sensitive   = true
}

variable "proxmox_node" {
  description = "Target Proxmox node name"
  type        = string
  default     = "pve"
}

variable "proxmox_tls_insecure" {
  description = "Skip TLS verification for Proxmox API (use only for self-signed certs)"
  type        = bool
  default     = false
}

#------------------------------------------------------------------------------
# VM CONFIGURATION
#------------------------------------------------------------------------------
variable "vm_hostname" {
  description = "VM hostname"
  type        = string
  default     = "apex-prod"
}

variable "vm_template_name" {
  description = "Cloud-init template to clone (AlmaLinux 10 or Rocky 10)"
  type        = string
  default     = "almalinux-10-cloud"
}

variable "vm_id" {
  description = "VM ID in Proxmox (0 = auto-assign)"
  type        = number
  default     = 0
}

variable "vm_cpu_cores" {
  description = "Number of CPU cores"
  type        = number
  default     = 8
}

variable "vm_memory_mb" {
  description = "Memory in MB"
  type        = number
  default     = 16384 # 16GB
}

variable "vm_disk_size" {
  description = "Root disk size (e.g., 100G)"
  type        = string
  default     = "100G"
}

variable "vm_storage_pool" {
  description = "Proxmox storage pool for VM disks"
  type        = string
  default     = "local-lvm"
}

variable "vm_tags" {
  description = "VM tags for organization"
  type        = list(string)
  default     = ["oracle", "apex", "production"]
}

#------------------------------------------------------------------------------
# NETWORK CONFIGURATION
#------------------------------------------------------------------------------
variable "network_bridge" {
  description = "Proxmox network bridge"
  type        = string
  default     = "vmbr0"
}

variable "vm_ip_address" {
  description = "Static IP address for VM (CIDR notation, e.g., 10.0.1.100/24)"
  type        = string
}

variable "network_gateway" {
  description = "Network gateway IP"
  type        = string
}

variable "dns_servers" {
  description = "DNS server IPs"
  type        = list(string)
  default     = ["1.1.1.1", "8.8.8.8"]
}

variable "internal_network_cidr" {
  description = "Internal network CIDR for SSH access (e.g., 10.0.0.0/8)"
  type        = string
  default     = "10.0.0.0/8"
}

#------------------------------------------------------------------------------
# SSH CONFIGURATION
#------------------------------------------------------------------------------
variable "admin_username" {
  description = "Admin user to create on VM"
  type        = string
  default     = "apex"
}

variable "ssh_public_key" {
  description = "SSH public key for admin user"
  type        = string
}

variable "ssh_private_key_path" {
  description = "Path to SSH private key for provisioning"
  type        = string
  default     = "~/.ssh/id_ed25519"
}

#------------------------------------------------------------------------------
# SECRET MANAGER CONFIGURATION
#------------------------------------------------------------------------------
variable "secrets_provider" {
  description = "Secret manager provider: bitwarden, vaultwarden, infisical, infisical-selfhosted"
  type        = string
  default     = "bitwarden"

  validation {
    condition     = contains(["bitwarden", "vaultwarden", "infisical", "infisical-selfhosted"], var.secrets_provider)
    error_message = "secrets_provider must be one of: bitwarden, vaultwarden, infisical, infisical-selfhosted"
  }
}

# Bitwarden Secrets Manager
variable "bws_access_token" {
  description = "Bitwarden Secrets Manager access token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "bws_project_id" {
  description = "Bitwarden Secrets Manager project ID"
  type        = string
  default     = ""
}

variable "bws_api_url" {
  description = "Vaultwarden API URL (for self-hosted, leave empty for cloud)"
  type        = string
  default     = ""
}

# Infisical
variable "infisical_token" {
  description = "Infisical Universal Auth token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "infisical_project_id" {
  description = "Infisical project ID"
  type        = string
  default     = ""
}

variable "infisical_environment" {
  description = "Infisical environment (dev/staging/prod)"
  type        = string
  default     = "prod"
}

variable "infisical_api_url" {
  description = "Infisical API URL (for self-hosted, leave empty for cloud)"
  type        = string
  default     = ""
}

#------------------------------------------------------------------------------
# APPLICATION CONFIGURATION
#------------------------------------------------------------------------------
variable "project_git_repo" {
  description = "Git repository URL for the Oracle APEX project"
  type        = string
}

variable "project_git_branch" {
  description = "Git branch to deploy"
  type        = string
  default     = "main"
}

variable "deploy_path" {
  description = "Path on VM for deployment"
  type        = string
  default     = "/opt/oracle-apex"
}

variable "apex_domain" {
  description = "Domain for APEX (used with Cloudflare Tunnel)"
  type        = string
}

variable "apex_admin_email" {
  description = "APEX administrator email"
  type        = string
}

variable "cloudflare_tunnel_token" {
  description = "Cloudflare Tunnel token"
  type        = string
  sensitive   = true
}

#------------------------------------------------------------------------------
# REGIONAL SETTINGS
#------------------------------------------------------------------------------
variable "timezone" {
  description = "System timezone"
  type        = string
  default     = "Europe/Budapest"
}
