# Proxmox VM Module - Main Configuration
#
# Creates a VM from a cloud-init template with security hardening

resource "proxmox_vm_qemu" "vm" {
  name        = var.name
  target_node = var.target_node
  clone       = var.clone_template
  vmid        = var.vm_id > 0 ? var.vm_id : null

  # VM Settings
  agent       = 1 # QEMU Guest Agent
  os_type     = "cloud-init"
  qemu_os     = "l26" # Linux 2.6+ kernel
  bios        = "seabios"

  # Boot configuration
  boot     = "order=scsi0"
  bootdisk = "scsi0"

  # CPU
  cores   = var.cores
  sockets = 1
  cpu     = "host"
  numa    = false

  # Memory
  memory  = var.memory
  balloon = 0 # Disable ballooning for Oracle DB stability

  # SCSI Controller
  scsihw = "virtio-scsi-single"

  # Disks
  disks {
    scsi {
      scsi0 {
        disk {
          size       = var.disk_size
          storage    = var.storage_pool
          iothread   = true
          discard    = true
          emulatessd = true
        }
      }
    }
    ide {
      ide2 {
        cloudinit {
          storage = var.storage_pool
        }
      }
    }
  }

  # Network
  network {
    model    = "virtio"
    bridge   = var.network_bridge
    firewall = true
  }

  # Cloud-init configuration
  ipconfig0  = "ip=${var.ip_address},gw=${var.gateway}"
  nameserver = join(" ", var.dns_servers)
  ciuser     = var.ci_user
  sshkeys    = var.ssh_public_key

  # Custom cloud-init user-data (if provided)
  cicustom = var.cloud_init_user_data != "" ? "user=local:snippets/${var.name}-user.yaml" : null

  # Tags
  tags = join(";", var.tags)

  # Lifecycle
  lifecycle {
    ignore_changes = [
      network,
      cipassword,
      sshkeys,
    ]
  }

  # Timeouts
  timeouts {
    create = "30m"
    delete = "10m"
  }
}

# Upload cloud-init user-data as snippet (if provided)
resource "local_file" "cloud_init_user_data" {
  count    = var.cloud_init_user_data != "" ? 1 : 0
  content  = var.cloud_init_user_data
  filename = "${path.module}/files/${var.name}-user.yaml"
}
