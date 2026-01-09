# Production Environment Configuration
#
# This file configures the production deployment of Oracle APEX.
# Copy terraform.tfvars.example to terraform.tfvars and fill in your values.

terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}

module "apex_production" {
  source = "../../"

  # Proxmox - from tfvars
  proxmox_api_url          = var.proxmox_api_url
  proxmox_api_token_id     = var.proxmox_api_token_id
  proxmox_api_token_secret = var.proxmox_api_token_secret
  proxmox_node             = var.proxmox_node
  proxmox_tls_insecure     = var.proxmox_tls_insecure

  # VM
  vm_hostname      = var.vm_hostname
  vm_template_name = var.vm_template_name
  vm_id            = var.vm_id
  vm_cpu_cores     = var.vm_cpu_cores
  vm_memory_mb     = var.vm_memory_mb
  vm_disk_size     = var.vm_disk_size
  vm_storage_pool  = var.vm_storage_pool
  vm_tags          = var.vm_tags

  # Network
  network_bridge        = var.network_bridge
  vm_ip_address         = var.vm_ip_address
  network_gateway       = var.network_gateway
  dns_servers           = var.dns_servers
  internal_network_cidr = var.internal_network_cidr

  # SSH
  admin_username       = var.admin_username
  ssh_public_key       = var.ssh_public_key
  ssh_private_key_path = var.ssh_private_key_path

  # Secrets
  secrets_provider      = var.secrets_provider
  bws_access_token      = var.bws_access_token
  bws_project_id        = var.bws_project_id
  bws_api_url           = var.bws_api_url
  infisical_token       = var.infisical_token
  infisical_project_id  = var.infisical_project_id
  infisical_environment = var.infisical_environment
  infisical_api_url     = var.infisical_api_url

  # Application
  project_git_repo        = var.project_git_repo
  project_git_branch      = var.project_git_branch
  deploy_path             = var.deploy_path
  apex_domain             = var.apex_domain
  apex_admin_email        = var.apex_admin_email
  cloudflare_tunnel_token = var.cloudflare_tunnel_token

  # Regional
  timezone = var.timezone
}

# Re-export outputs
output "vm_id" {
  value = module.apex_production.vm_id
}

output "vm_ip_address" {
  value = module.apex_production.vm_ip_address
}

output "ssh_command" {
  value = module.apex_production.ssh_command
}

output "apex_url" {
  value = module.apex_production.apex_url
}

output "deployment_info" {
  value = module.apex_production.deployment_info
}
