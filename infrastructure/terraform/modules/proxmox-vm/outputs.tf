# Proxmox VM Module - Outputs

output "vm_id" {
  description = "Proxmox VM ID"
  value       = proxmox_vm_qemu.vm.vmid
}

output "ip_address" {
  description = "VM IP address (without CIDR)"
  value       = split("/", var.ip_address)[0]
}

output "ip_address_cidr" {
  description = "VM IP address with CIDR notation"
  value       = var.ip_address
}

output "name" {
  description = "VM name"
  value       = proxmox_vm_qemu.vm.name
}

output "target_node" {
  description = "Proxmox node"
  value       = proxmox_vm_qemu.vm.target_node
}
