# Cloud-init Module - Variables

variable "hostname" {
  description = "VM hostname"
  type        = string
}

variable "admin_username" {
  description = "Admin user to create"
  type        = string
  default     = "apex"
}

variable "ssh_public_key" {
  description = "SSH public key for admin user"
  type        = string
}

variable "timezone" {
  description = "System timezone"
  type        = string
  default     = "UTC"
}

variable "internal_network_cidr" {
  description = "Internal network CIDR for SSH access"
  type        = string
  default     = "10.0.0.0/8"
}

variable "packages" {
  description = "Additional packages to install"
  type        = list(string)
  default     = []
}
