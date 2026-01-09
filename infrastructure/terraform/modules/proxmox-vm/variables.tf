# Proxmox VM Module - Variables

variable "name" {
  description = "VM name/hostname"
  type        = string
}

variable "target_node" {
  description = "Proxmox node to create VM on"
  type        = string
}

variable "clone_template" {
  description = "Template to clone from"
  type        = string
}

variable "vm_id" {
  description = "VM ID (0 = auto-assign)"
  type        = number
  default     = 0
}

variable "cores" {
  description = "Number of CPU cores"
  type        = number
  default     = 4
}

variable "memory" {
  description = "Memory in MB"
  type        = number
  default     = 8192
}

variable "disk_size" {
  description = "Root disk size"
  type        = string
  default     = "50G"
}

variable "storage_pool" {
  description = "Storage pool for disks"
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Network bridge"
  type        = string
  default     = "vmbr0"
}

variable "ip_address" {
  description = "IP address in CIDR notation"
  type        = string
}

variable "gateway" {
  description = "Network gateway"
  type        = string
}

variable "dns_servers" {
  description = "DNS servers"
  type        = list(string)
  default     = ["1.1.1.1"]
}

variable "ssh_public_key" {
  description = "SSH public key for cloud-init"
  type        = string
}

variable "ci_user" {
  description = "Cloud-init user"
  type        = string
  default     = "apex"
}

variable "cloud_init_user_data" {
  description = "Cloud-init user-data content"
  type        = string
  default     = ""
}

variable "tags" {
  description = "VM tags"
  type        = list(string)
  default     = []
}
