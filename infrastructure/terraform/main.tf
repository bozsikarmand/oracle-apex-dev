# Oracle APEX Proxmox Infrastructure - Main Configuration
#
# This root module orchestrates the deployment of Oracle APEX
# to a Proxmox VM with security hardening and secret management.

#------------------------------------------------------------------------------
# PROVIDER CONFIGURATION
#------------------------------------------------------------------------------
provider "proxmox" {
  pm_api_url          = var.proxmox_api_url
  pm_api_token_id     = var.proxmox_api_token_id
  pm_api_token_secret = var.proxmox_api_token_secret
  pm_tls_insecure     = var.proxmox_tls_insecure

  # Parallel operations
  pm_parallel = 2

  # Logging
  pm_log_enable = true
  pm_log_file   = "terraform-proxmox.log"
  pm_log_levels = {
    _default    = "debug"
    _capturelog = ""
  }
}

#------------------------------------------------------------------------------
# CLOUD-INIT CONFIGURATION
#------------------------------------------------------------------------------
module "cloud_init" {
  source = "./modules/cloud-init"

  hostname              = var.vm_hostname
  admin_username        = var.admin_username
  ssh_public_key        = var.ssh_public_key
  timezone              = var.timezone
  internal_network_cidr = var.internal_network_cidr
}

#------------------------------------------------------------------------------
# PROXMOX VM
#------------------------------------------------------------------------------
module "proxmox_vm" {
  source = "./modules/proxmox-vm"

  # VM Configuration
  name           = var.vm_hostname
  target_node    = var.proxmox_node
  clone_template = var.vm_template_name
  vm_id          = var.vm_id

  # Resources
  cores        = var.vm_cpu_cores
  memory       = var.vm_memory_mb
  disk_size    = var.vm_disk_size
  storage_pool = var.vm_storage_pool

  # Network
  network_bridge = var.network_bridge
  ip_address     = var.vm_ip_address
  gateway        = var.network_gateway
  dns_servers    = var.dns_servers

  # SSH
  ci_user        = var.admin_username
  ssh_public_key = var.ssh_public_key

  # Cloud-init
  cloud_init_user_data = module.cloud_init.user_data

  # Tags
  tags = var.vm_tags
}

#------------------------------------------------------------------------------
# APPLICATION PROVISIONING
#------------------------------------------------------------------------------
module "provisioner" {
  source = "./modules/provisioner"

  depends_on = [module.proxmox_vm]

  # Connection
  host                 = module.proxmox_vm.ip_address
  ssh_user             = var.admin_username
  ssh_private_key_path = var.ssh_private_key_path

  # Project
  project_git_repo   = var.project_git_repo
  project_git_branch = var.project_git_branch
  deploy_path        = var.deploy_path

  # Secrets - Bitwarden
  secrets_provider = var.secrets_provider
  bws_access_token = var.bws_access_token
  bws_project_id   = var.bws_project_id
  bws_api_url      = var.bws_api_url

  # Secrets - Infisical
  infisical_token       = var.infisical_token
  infisical_project_id  = var.infisical_project_id
  infisical_environment = var.infisical_environment
  infisical_api_url     = var.infisical_api_url

  # Cloudflare
  cloudflare_tunnel_token = var.cloudflare_tunnel_token

  # Application
  apex_domain      = var.apex_domain
  apex_admin_email = var.apex_admin_email
  timezone         = var.timezone
}
