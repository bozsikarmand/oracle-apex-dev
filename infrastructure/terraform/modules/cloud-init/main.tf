# Cloud-init Module - Main Configuration
#
# Generates cloud-init user-data with security hardening

locals {
  # Default packages for Oracle APEX deployment
  default_packages = [
    # Container runtime
    "podman",
    "podman-compose",
    "buildah",
    "skopeo",
    # Utilities
    "git",
    "curl",
    "wget",
    "jq",
    "vim-enhanced",
    "htop",
    "unzip",
    "tar",
    # Security
    "firewalld",
    "fail2ban",
    "audit",
    "aide",
    # Automatic updates
    "dnf-automatic",
    # Monitoring
    "cockpit",
    "cockpit-podman",
  ]

  all_packages = distinct(concat(local.default_packages, var.packages))
}

# Generate cloud-init user-data from template
data "template_file" "user_data" {
  template = file("${path.module}/templates/user-data.yaml.tpl")

  vars = {
    hostname              = var.hostname
    admin_username        = var.admin_username
    ssh_public_key        = var.ssh_public_key
    timezone              = var.timezone
    internal_network_cidr = var.internal_network_cidr
    packages_yaml         = yamlencode(local.all_packages)
  }
}

output "user_data" {
  description = "Cloud-init user-data content"
  value       = data.template_file.user_data.rendered
}

output "packages" {
  description = "List of packages to be installed"
  value       = local.all_packages
}
