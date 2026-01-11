# Oracle APEX Proxmox Infrastructure

Terraform configuration for automated Oracle APEX deployment on Proxmox VM.

**[Magyar verzió / Hungarian version](README.md)** | **[Docs](../../docs/en/PROXMOX_DEPLOYMENT_GUIDE.md)**

## Architecture

```
Terraform (local machine)
    │
    ├─► Proxmox API (VM creation)
    │       └─► AlmaLinux 10 / Rocky 10 VM
    │               ├─► Cloud-init (security hardening)
    │               └─► Provisioner (application deployment)
    │
    └─► Secret Manager (Bitwarden/Infisical)
            └─► Passwords → Podman secrets
```

**Final stack on VM:**
```
Internet → Cloudflare Tunnel → Traefik → ORDS/Tomcat → Oracle DB
```

## Prerequisites

- Terraform >= 1.5.0
- SOPS >= 3.8.0
- age (for encryption)
- Proxmox VE 8.x
- AlmaLinux 10 or Rocky 10 cloud image template
- Cloudflare account with tunnel
- Bitwarden Secrets Manager or Infisical

## Quick Start

### 1. Generate Age Key

```bash
# Install age
# Fedora: sudo dnf install age
# macOS: brew install age

# Generate key
make keygen
```

The generated key will be at: `~/.config/sops/age/keys.txt`

### 2. Update SOPS Configuration

Copy the public key and update the `.sops.yaml` file:

```bash
grep "public key:" ~/.config/sops/age/keys.txt
```

Replace the `age1xxx...` value in `.sops.yaml` with your own key.

### 3. Set Variables

```bash
cd environments/production
cp ../../terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and fill in:

- Proxmox API credentials
- VM specifications
- Network settings
- SSH key
- Secret manager credentials
- Cloudflare tunnel token
- Domain and email

### 4. Deploy

```bash
# From project root
cd infrastructure/terraform

# Initialize
make init

# Review plan
make plan

# Deploy
make apply
```

### 5. Access

```bash
# SSH to VM
make ssh

# Or directly
ssh apex@<VM_IP>

# APEX URL
https://your-domain.com/ords/apex
```

## Directory Structure

```
infrastructure/terraform/
├── main.tf                 # Main module
├── variables.tf            # Variables
├── outputs.tf              # Outputs
├── versions.tf             # Provider versions
├── Makefile                # Automation
├── .sops.yaml              # SOPS config
├── .gitignore              # Git ignore
├── terraform.tfvars.example
│
├── modules/
│   ├── proxmox-vm/         # VM creation
│   ├── cloud-init/         # Security hardening
│   │   └── templates/
│   │       └── user-data.yaml.tpl
│   └── provisioner/        # App deployment
│       └── scripts/
│           ├── install-podman.sh
│           ├── setup-secrets.sh
│           └── deploy-apex.sh
│
└── environments/
    ├── dev/
    ├── staging/
    └── production/
        ├── main.tf
        ├── variables.tf
        └── terraform.tfvars  # (in gitignore)
```

## Makefile Commands

```bash
make help           # Help
make keygen         # Generate age key
make init           # Terraform init
make plan           # Terraform plan
make apply          # Terraform apply
make destroy        # Terraform destroy
make encrypt        # Encrypt files
make decrypt        # Decrypt files
make clean          # Delete plaintext
make ssh            # SSH to VM
make fmt            # Format code
make validate       # Validate config
```

## Security Hardening

Cloud-init automatically applies:

### SSH
- Root login disabled
- Key-based auth only
- MaxAuthTries: 3
- AllowTcpForwarding: no

### Firewall
- SSH only from internal network
- No open ports externally
- Cloudflare Tunnel outbound only

### Kernel
- Reverse path filtering
- ICMP redirect disabled
- SYN cookie protection
- ASLR enabled

### SELinux
- Enforcing mode
- Container booleans

### Services
- Fail2ban active
- Auditd monitoring
- Automatic security updates

## Secret Management

### Bitwarden Secrets Manager

Required secrets in Bitwarden:
- `oracle_db_password` - DB password (required)
- `oracle_apex_admin_password` - APEX admin (required)
- `oracle_apex_public_user_password` - (optional)
- `oracle_apex_listener_password` - (optional)
- `oracle_apex_rest_public_user_password` - (optional)

### Infisical

Same secret names, in Infisical environment.

## Terraform State Encryption

State file contains sensitive data. We protect it with SOPS+age encryption:

```bash
# Encrypt (automatic after plan/apply)
make encrypt

# Manual encryption
sops -e terraform.tfstate > terraform.tfstate.enc

# Decrypt
sops -d terraform.tfstate.enc > terraform.tfstate
```

**Important:** Only commit `.enc` files!

## Troubleshooting

### Proxmox Connection Error

```bash
# Check credentials
curl -k "https://proxmox:8006/api2/json/access/ticket" \
  -d "username=terraform@pam&password=xxx"
```

### VM Won't Boot

```bash
# Check cloud-init log on Proxmox console
# On VM: /var/log/cloud-init.log
```

### Secret Manager Error

```bash
# Bitwarden test
BWS_ACCESS_TOKEN=xxx bws secret list

# Infisical test
infisical export --token=xxx --projectId=xxx --env=prod
```

### Podman Container Won't Start

```bash
# SSH to VM and check
podman ps -a
podman logs apex-prod-server
```

## Multiple Environments

```bash
# Dev environment
make plan ENV=dev
make apply ENV=dev

# Staging
make plan ENV=staging
make apply ENV=staging
```

## Security Notes

1. **Never commit:**
   - `terraform.tfvars`
   - `terraform.tfstate`
   - Age private key

2. **Always encrypt** state before commit

3. **Minimum Proxmox permissions:**
   - VM.Allocate
   - VM.Config.*
   - Datastore.AllocateSpace
   - SDN.Use (if using SDN)

4. **SSH key rotation** regularly

5. **Secret manager token** expiration
