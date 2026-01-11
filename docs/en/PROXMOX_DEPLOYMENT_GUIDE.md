# Oracle APEX Proxmox Production Deployment - Complete Guide

This guide walks you through the automated deployment of Oracle APEX in a Proxmox virtualization environment using OpenTofu (Terraform).

**[Magyar verzió / Hungarian version](../hu/PROXMOX_DEPLOYMENT_GUIDE.md)**

---

## Prerequisites

- Proxmox VE 8.x server
- Local machine with Linux (Fedora/RHEL/Ubuntu)
- Bitwarden account (Secrets Manager)
- Cloudflare account (domain management and Tunnel)
- SSH key pair

---

## Step 1: Install Tools on Local Machine

```bash
# Fedora/RHEL
sudo dnf install -y opentofu sops age

# Ubuntu/Debian
# OpenTofu: https://opentofu.org/docs/intro/install/
# sudo apt install sops age

# Verify installation
tofu --version    # >= 1.6.0
sops --version    # >= 3.8.0
age --version     # >= 1.0.0
```

---

## Step 2: Create Proxmox API Token

On the Proxmox web interface (`https://<proxmox-ip>:8006`):

### 2.1 Create User (Optional)

1. **Datacenter → Permissions → Users**
2. Click "Add"
3. User name: `terraform`
4. Realm: `pam`
5. Set password

### 2.2 Create API Token

1. **Datacenter → Permissions → API Tokens**
2. Click "Add"
3. User: `terraform@pam` (or `root@pam`)
4. Token ID: `terraform-token`
5. **Privilege Separation: DISABLED** (important!)
6. Click "Add"

### 2.3 Record the Credentials

- **Token ID:** `terraform@pam!terraform-token`
- **Secret:** `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` (shown only once!)

### 2.4 Set Permissions (if separate user)

1. **Datacenter → Permissions → Add → User Permission**
2. Path: `/`
3. User: `terraform@pam`
4. Role: `Administrator` (or custom role with minimal permissions)

**Minimum permissions for custom role:**
- VM.Allocate
- VM.Config.*
- VM.Monitor
- VM.Audit
- Datastore.AllocateSpace
- Datastore.Audit
- Sys.Modify (for cloud-init)

---

## Step 3: Create Cloud-init VM Template on Proxmox

SSH into the Proxmox server and run:

```bash
# Download Rocky Linux 10
cd /var/lib/vz/template/iso/
wget https://dl.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2

# Create VM for the template (ID: 9000)
qm create 9000 --name "rocky-10-cloud" --memory 2048 --cores 2 --net0 virtio,bridge=vmbr0

# Import disk
qm importdisk 9000 Rocky-10-GenericCloud-Base.latest.x86_64.qcow2 local-lvm

# Configure VM
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot c --bootdisk scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1

# Convert to template
qm template 9000

echo "Template ready: rocky-10-cloud (ID: 9000)"
```

**Alternative with AlmaLinux 10:**

```bash
wget https://repo.almalinux.org/almalinux/10/cloud/x86_64/images/AlmaLinux-10-GenericCloud-latest.x86_64.qcow2
# Same steps, just change the filename
```

---

## Step 4: Configure Bitwarden Secrets Manager

### 4.1 Activate Bitwarden Secrets Manager

1. Open: `https://vault.bitwarden.com`
2. Go to: **Organizations → Secrets Manager**
3. Activate if not already enabled

### 4.2 Create Project

1. **Projects → New Project**
2. Name: `oracle-apex-prod`
3. After saving, note the **Project ID** (from URL or details)

### 4.3 Create Secrets

Create the following secrets within the project:

| Secret Name | Description | Required |
|-------------|-------------|----------|
| `oracle_db_password` | Oracle DB SYS/SYSTEM password | Yes |
| `oracle_apex_admin_password` | APEX ADMIN user password | Yes |
| `oracle_apex_public_user_password` | APEX_PUBLIC_USER password | No* |
| `oracle_apex_listener_password` | APEX_LISTENER password | No* |
| `oracle_apex_rest_public_user_password` | APEX_REST_PUBLIC_USER password | No* |

*If not specified, uses `oracle_apex_admin_password` value.

**Password requirements:**
- 12-30 characters long
- Must contain: uppercase, lowercase, number, special character
- **FORBIDDEN characters:** `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- **Allowed special characters:** `~ - _ + =`

**Example valid password:** `Ora2025~SecureDB_Pass`

### 4.4 Create Machine Account

1. **Machine Accounts → New Machine Account**
2. Name: `terraform-provisioner`
3. **Access → Add Access**
4. Select: `oracle-apex-prod` project
5. Permission: **Read**

### 4.5 Generate Access Token

1. Open the created Machine Account
2. **Access Tokens → Create Access Token**
3. Name: `terraform-token`
4. Expiration: choose appropriate expiration
5. **IMPORTANT:** Copy and save the token securely!

Token format: `0.xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.xxxxxxxx...`

---

## Step 5: Create Cloudflare Tunnel

### 5.1 Create Tunnel

1. Open: `https://dash.cloudflare.com`
2. Select your domain
3. **Zero Trust → Networks → Tunnels**
4. **Create a tunnel**
5. Connector: **Cloudflared**
6. Tunnel name: `apex-prod`

### 5.2 Save Token

On the installation page ("Install and run a connector") you'll see:

```
cloudflared service install <TOKEN>
```

**Copy and save the TOKEN value!**

Format: `eyJhIjoiNjk...` (long base64 string)

### 5.3 Configure Public Hostname

1. In tunnel settings: **Public Hostnames → Add a public hostname**
2. Fill in:
   - **Subdomain:** `apex` (or your preference)
   - **Domain:** `example.com` (your domain)
   - **Type:** HTTPS
   - **URL:** `localhost:9443`

3. **Additional application settings:**
   - TLS → **No TLS Verify:** ON (because VM uses self-signed cert)

4. Save hostname

**Result:** `https://apex.example.com` → APEX running on VM

---

## Step 6: Age Key and SOPS Configuration

### 6.1 Generate Age Key

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform

# Generate key (creates: ~/.config/sops/age/keys.txt)
make keygen
```

### 6.2 Extract Public Key

```bash
grep "public key:" ~/.config/sops/age/keys.txt
```

Example output:
```
# public key: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
```

### 6.3 Update SOPS Configuration

Edit the `.sops.yaml` file:

```bash
nano .sops.yaml
```

Replace the age key with your own:

```yaml
creation_rules:
  - path_regex: \.tfstate$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
  - path_regex: \.tfvars$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
```

---

## Step 7: Fill in Terraform Variables

### 7.1 Create File

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform/environments/production

# Copy example file
cp ../../terraform.tfvars.example terraform.tfvars

# Edit
nano terraform.tfvars
```

### 7.2 Fill in Variables

```hcl
#------------------------------------------------------------------------------
# PROXMOX CONFIGURATION
#------------------------------------------------------------------------------
proxmox_api_url          = "https://192.168.1.10:8006/api2/json"  # Proxmox IP
proxmox_api_token_id     = "terraform@pam!terraform-token"
proxmox_api_token_secret = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"  # From step 2
proxmox_node             = "pve"           # Proxmox node name (visible in Datacenter)
proxmox_tls_insecure     = true            # true if self-signed cert

#------------------------------------------------------------------------------
# VM CONFIGURATION
#------------------------------------------------------------------------------
vm_hostname      = "apex-prod"
vm_template_name = "rocky-10-cloud"        # Template name from step 3
vm_id            = 0                        # 0 = automatic ID
vm_cpu_cores     = 8                        # Recommended: min. 4, ideal: 8
vm_memory_mb     = 16384                    # 16GB RAM (min. 8GB)
vm_disk_size     = "100G"                   # Min. 50GB recommended
vm_storage_pool  = "local-lvm"              # Proxmox storage pool

#------------------------------------------------------------------------------
# NETWORK
#------------------------------------------------------------------------------
network_bridge        = "vmbr0"             # Proxmox bridge name
vm_ip_address         = "192.168.1.100/24"  # Available static IP on network
network_gateway       = "192.168.1.1"       # Router/gateway IP
dns_servers           = ["1.1.1.1", "8.8.8.8"]
internal_network_cidr = "192.168.1.0/24"    # SSH only from this range

#------------------------------------------------------------------------------
# SSH CONFIGURATION
#------------------------------------------------------------------------------
admin_username       = "apex"
ssh_public_key       = "ssh-ed25519 AAAA... user@hostname"  # ~/.ssh/id_ed25519.pub content
ssh_private_key_path = "~/.ssh/id_ed25519"

#------------------------------------------------------------------------------
# BITWARDEN SECRETS MANAGER
#------------------------------------------------------------------------------
secrets_provider = "bitwarden"
bws_access_token = "0.xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.xxxxxx..."  # From step 4
bws_project_id   = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"              # From step 4
bws_api_url      = ""  # Empty = Bitwarden cloud, or Vaultwarden URL

#------------------------------------------------------------------------------
# APPLICATION CONFIGURATION
#------------------------------------------------------------------------------
project_git_repo        = "https://github.com/your-username/oracle-apex-dev.git"
project_git_branch      = "main"
deploy_path             = "/opt/oracle-apex"
apex_domain             = "apex.example.com"    # Domain set in step 5
apex_admin_email        = "admin@example.com"
cloudflare_tunnel_token = "eyJhIjoiNjk..."      # From step 5

#------------------------------------------------------------------------------
# REGIONAL SETTINGS
#------------------------------------------------------------------------------
timezone = "Europe/Budapest"
```

---

## Step 8: Run Deployment

### 8.1 Initialize

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform

# Download providers and modules
make init
```

### 8.2 Review Plan

```bash
make plan
```

This shows what Terraform will create:
- 1 VM on Proxmox
- Cloud-init configuration
- Provisioner script execution

### 8.3 Start Deployment

```bash
make apply
```

Answer `yes` when prompted.

### 8.4 Wait

The complete process takes **15-30 minutes**:

1. VM creation on Proxmox (~2 min)
2. Cloud-init execution, security hardening (~3 min)
3. Podman installation (~2 min)
4. Fetch secrets from Bitwarden (~1 min)
5. Oracle Database container startup (~5-10 min)
6. APEX installation in database (~5 min)
7. ORDS/Tomcat startup (~2 min)
8. Cloudflare Tunnel connection (~1 min)

---

## Step 9: Verification and First Login

### 9.1 SSH Connection to VM

```bash
# From Makefile
make ssh

# Or directly
ssh apex@192.168.1.100
```

### 9.2 Check Containers

```bash
# On the VM
podman ps

# Expected output:
# CONTAINER ID  IMAGE                           STATUS         NAMES
# xxxx          oracle-database-free:26ai       Up X minutes   apex-prod-database
# xxxx          oracle-apex-server:latest       Up X minutes   apex-prod-server
# xxxx          traefik:v3.3.6                  Up X minutes   apex-prod-traefik
# xxxx          cloudflare/cloudflared:latest   Up X minutes   apex-prod-tunnel
```

### 9.3 View Logs

```bash
# Database logs
podman logs apex-prod-database

# ORDS/Server logs
podman logs apex-prod-server

# Tunnel logs
podman logs apex-prod-tunnel
```

### 9.4 Access APEX

Open in browser:

```
https://apex.example.com/ords/apex
```

**First login:**
- Workspace: `INTERNAL`
- Username: `ADMIN`
- Password: The `oracle_apex_admin_password` you set in Bitwarden

---

## 10. Useful Commands

### Makefile Commands

```bash
make help      # List all commands
make init      # Terraform initialization
make plan      # View plan
make apply     # Deploy/update
make destroy   # Delete VM (WARNING!)
make ssh       # SSH connection to VM
make encrypt   # Encrypt state file
make decrypt   # Decrypt state file
make fmt       # Format Terraform files
make validate  # Validate configuration
```

### Commands on VM

```bash
# Container status
podman ps -a

# Restart container
podman restart apex-prod-server

# Redeploy APEX
cd /opt/oracle-apex
podman-compose -f deploy/docker/docker-compose.prod.yml down
podman-compose -f deploy/docker/docker-compose.prod.yml up -d

# List secrets
podman secret ls
```

---

## Troubleshooting

### Proxmox Connection Error

```bash
# API test
curl -k "https://PROXMOX_IP:8006/api2/json/version" \
  -H "Authorization: PVEAPIToken=terraform@pam!terraform-token=SECRET"
```

### VM Won't Boot

1. Open VM console in Proxmox web interface
2. Check: `/var/log/cloud-init.log`

### Bitwarden Connection Error

```bash
# Local test
export BWS_ACCESS_TOKEN="0.xxxxx..."
bws secret list
```

### Container Won't Start

```bash
# On VM
podman logs apex-prod-database
podman logs apex-prod-server

# Common cause: insufficient RAM or disk space
df -h
free -h
```

### APEX Not Accessible

```bash
# Check Tunnel on VM
podman logs apex-prod-tunnel

# On Cloudflare dashboard: Zero Trust → Tunnels
# Status: should be HEALTHY
```

---

## Security Notes

1. **Never commit to version control:**
   - `terraform.tfvars` (sensitive data)
   - `terraform.tfstate` (passwords in plain text)
   - `~/.config/sops/age/keys.txt` (private key)

2. **Always encrypt state file before commit:**
   ```bash
   make encrypt
   ```

3. **Regular security updates:**
   - VM automatically installs security updates
   - Update container images: `podman pull` then restart

4. **SSH key and token rotation:**
   - SSH keys: annually
   - Bitwarden token: according to expiration
   - Cloudflare tunnel token: as needed

---

## Summary Checklist

| # | Task | Command/Location |
|---|------|------------------|
| 1 | OpenTofu, SOPS, age installed | `tofu --version` |
| 2 | Proxmox API token created | Proxmox UI |
| 3 | Cloud-init template ready | `qm list \| grep cloud` |
| 4 | Bitwarden secrets created | Bitwarden Secrets Manager |
| 5 | Cloudflare Tunnel configured | Cloudflare Zero Trust |
| 6 | Age key generated | `~/.config/sops/age/keys.txt` |
| 7 | .sops.yaml updated | `.sops.yaml` |
| 8 | terraform.tfvars filled in | `environments/production/` |
| 9 | `make apply` successful | Terminal output |
| 10 | APEX accessible | `https://apex.example.com` |

---

## Support

If you encounter problems:

1. Check the logs (`podman logs`)
2. Review Terraform output
3. See Troubleshooting section
4. GitHub Issues: https://github.com/your-repo/oracle-apex-dev/issues
