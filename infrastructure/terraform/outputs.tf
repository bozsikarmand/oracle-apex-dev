# Terraform Outputs for Oracle APEX Proxmox Infrastructure

output "vm_id" {
  description = "Proxmox VM ID"
  value       = module.proxmox_vm.vm_id
}

output "vm_ip_address" {
  description = "VM IP address"
  value       = module.proxmox_vm.ip_address
}

output "vm_hostname" {
  description = "VM hostname"
  value       = var.vm_hostname
}

output "ssh_command" {
  description = "SSH command to connect to the VM"
  value       = "ssh ${var.admin_username}@${module.proxmox_vm.ip_address}"
}

output "apex_url" {
  description = "Oracle APEX URL"
  value       = "https://${var.apex_domain}/ords/apex"
}

output "deployment_info" {
  description = "Complete deployment information"
  value = {
    vm_id         = module.proxmox_vm.vm_id
    vm_ip         = module.proxmox_vm.ip_address
    vm_hostname   = var.vm_hostname
    ssh_command   = "ssh ${var.admin_username}@${module.proxmox_vm.ip_address}"
    apex_url      = "https://${var.apex_domain}/ords/apex"
    logs_command  = "ssh ${var.admin_username}@${module.proxmox_vm.ip_address} 'podman logs -f apex-prod-server'"
    status_command = "ssh ${var.admin_username}@${module.proxmox_vm.ip_address} 'podman ps'"
  }
}
