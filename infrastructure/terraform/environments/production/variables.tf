# Production Environment Variables
# These are passed through to the root module

# Re-declare all variables from the root module
# This allows environment-specific tfvars to override defaults

#------------------------------------------------------------------------------
# PROXMOX
#------------------------------------------------------------------------------
variable "proxmox_api_url" {
  type = string
}

variable "proxmox_api_token_id" {
  type      = string
  sensitive = true
}

variable "proxmox_api_token_secret" {
  type      = string
  sensitive = true
}

variable "proxmox_node" {
  type    = string
  default = "pve"
}

variable "proxmox_tls_insecure" {
  type    = bool
  default = false
}

#------------------------------------------------------------------------------
# VM
#------------------------------------------------------------------------------
variable "vm_hostname" {
  type    = string
  default = "apex-prod"
}

variable "vm_template_name" {
  type    = string
  default = "almalinux-10-cloud"
}

variable "vm_id" {
  type    = number
  default = 0
}

variable "vm_cpu_cores" {
  type    = number
  default = 8
}

variable "vm_memory_mb" {
  type    = number
  default = 16384
}

variable "vm_disk_size" {
  type    = string
  default = "100G"
}

variable "vm_storage_pool" {
  type    = string
  default = "local-lvm"
}

variable "vm_tags" {
  type    = list(string)
  default = ["oracle", "apex", "production"]
}

#------------------------------------------------------------------------------
# NETWORK
#------------------------------------------------------------------------------
variable "network_bridge" {
  type    = string
  default = "vmbr0"
}

variable "vm_ip_address" {
  type = string
}

variable "network_gateway" {
  type = string
}

variable "dns_servers" {
  type    = list(string)
  default = ["1.1.1.1", "8.8.8.8"]
}

variable "internal_network_cidr" {
  type    = string
  default = "10.0.0.0/8"
}

#------------------------------------------------------------------------------
# SSH
#------------------------------------------------------------------------------
variable "admin_username" {
  type    = string
  default = "apex"
}

variable "ssh_public_key" {
  type = string
}

variable "ssh_private_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519"
}

#------------------------------------------------------------------------------
# SECRETS
#------------------------------------------------------------------------------
variable "secrets_provider" {
  type    = string
  default = "bitwarden"
}

variable "bws_access_token" {
  type      = string
  sensitive = true
  default   = ""
}

variable "bws_project_id" {
  type    = string
  default = ""
}

variable "bws_api_url" {
  type    = string
  default = ""
}

variable "infisical_token" {
  type      = string
  sensitive = true
  default   = ""
}

variable "infisical_project_id" {
  type    = string
  default = ""
}

variable "infisical_environment" {
  type    = string
  default = "prod"
}

variable "infisical_api_url" {
  type    = string
  default = ""
}

#------------------------------------------------------------------------------
# APPLICATION
#------------------------------------------------------------------------------
variable "project_git_repo" {
  type = string
}

variable "project_git_branch" {
  type    = string
  default = "main"
}

variable "deploy_path" {
  type    = string
  default = "/opt/oracle-apex"
}

variable "apex_domain" {
  type = string
}

variable "apex_admin_email" {
  type = string
}

variable "cloudflare_tunnel_token" {
  type      = string
  sensitive = true
}

#------------------------------------------------------------------------------
# REGIONAL
#------------------------------------------------------------------------------
variable "timezone" {
  type    = string
  default = "Europe/Budapest"
}
