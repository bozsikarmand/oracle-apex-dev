# Oracle APEX Proxmox Infrastructure

**[English version](README_EN.md)** | **[Részletes útmutató](../../docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md)**

Terraform konfiguráció Oracle APEX automatikus telepítéséhez Proxmox VM-en.

## Architektúra

```
Terraform (lokális gép)
    │
    ├─► Proxmox API (VM létrehozás)
    │       └─► AlmaLinux 10 / Rocky 10 VM
    │               ├─► Cloud-init (security hardening)
    │               └─► Provisioner (alkalmazás telepítés)
    │
    └─► Secret Manager (Bitwarden/Infisical)
            └─► Jelszavak → Podman secrets
```

**Végső stack a VM-en:**
```
Internet → Cloudflare Tunnel → Traefik → ORDS/Tomcat → Oracle DB
```

## Előfeltételek

- Terraform >= 1.5.0
- SOPS >= 3.8.0
- age (titkosításhoz)
- Proxmox VE 8.x
- AlmaLinux 10 vagy Rocky 10 cloud image template
- Cloudflare fiók tunnel-lel
- Bitwarden Secrets Manager vagy Infisical

## Gyors kezdés

### 1. Age kulcs generálása

```bash
# Telepítsd az age-t
# Fedora: sudo dnf install age
# macOS: brew install age

# Generáld a kulcsot
make keygen
```

A generált kulcs itt lesz: `~/.config/sops/age/keys.txt`

### 2. SOPS konfiguráció frissítése

Másold ki a publikus kulcsot és frissítsd a `.sops.yaml` fájlt:

```bash
grep "public key:" ~/.config/sops/age/keys.txt
```

Cseréld ki az `age1xxx...` értéket a `.sops.yaml`-ben a saját kulcsodra.

### 3. Változók beállítása

```bash
cd environments/production
cp ../../terraform.tfvars.example terraform.tfvars
```

Szerkeszd a `terraform.tfvars` fájlt és töltsd ki:

- Proxmox API adatok
- VM specifikációk
- Hálózati beállítások
- SSH kulcs
- Secret manager credentials
- Cloudflare tunnel token
- Domain és email

### 4. Telepítés

```bash
# A projekt gyökérkönyvtárából
cd infrastructure/terraform

# Inicializálás
make init

# Terv ellenőrzése
make plan

# Telepítés
make apply
```

### 5. Elérés

```bash
# SSH a VM-re
make ssh

# Vagy közvetlenül
ssh apex@<VM_IP>

# APEX URL
https://your-domain.com/ords/apex
```

## Könyvtárstruktúra

```
infrastructure/terraform/
├── main.tf                 # Fő modul
├── variables.tf            # Változók
├── outputs.tf              # Outputok
├── versions.tf             # Provider verziók
├── Makefile                # Automatizáció
├── .sops.yaml              # SOPS konfig
├── .gitignore              # Git ignore
├── terraform.tfvars.example
│
├── modules/
│   ├── proxmox-vm/         # VM létrehozás
│   ├── cloud-init/         # Security hardening
│   │   └── templates/
│   │       └── user-data.yaml.tpl
│   └── provisioner/        # App telepítés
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
        └── terraform.tfvars  # (gitignore-ban)
```

## Makefile parancsok

```bash
make help           # Súgó
make keygen         # Age kulcs generálás
make init           # Terraform init
make plan           # Terraform plan
make apply          # Terraform apply
make destroy        # Terraform destroy
make encrypt        # Titkosítás
make decrypt        # Visszafejtés
make clean          # Plaintext törlés
make ssh            # SSH a VM-re
make fmt            # Formázás
make validate       # Validálás
```

## Security Hardening

A cloud-init automatikusan alkalmazza:

### SSH
- Root login tiltva
- Csak kulcs alapú auth
- MaxAuthTries: 3
- AllowTcpForwarding: no

### Firewall
- Csak belső hálózatról SSH
- Nincs nyitott port kifelé
- Cloudflare Tunnel outbound

### Kernel
- Reverse path filtering
- ICMP redirect tiltva
- SYN cookie védelem
- ASLR engedélyezve

### SELinux
- Enforcing mód
- Container boolean-ok

### Szolgáltatások
- Fail2ban aktív
- Auditd monitoring
- Automatikus security update

## Secret Management

### Bitwarden Secrets Manager

Szükséges secretek a Bitwardenben:
- `oracle_db_password` - DB jelszó (kötelező)
- `oracle_apex_admin_password` - APEX admin (kötelező)
- `oracle_apex_public_user_password` - (opcionális)
- `oracle_apex_listener_password` - (opcionális)
- `oracle_apex_rest_public_user_password` - (opcionális)

### Infisical

Ugyanazok a secret nevek, de Infisical environmentben.

## Terraform State titkosítás

A state fájl érzékeny adatokat tartalmaz. SOPS+age titkosítással védjük:

```bash
# Titkosítás (automatikus plan/apply után)
make encrypt

# Kézi titkosítás
sops -e terraform.tfstate > terraform.tfstate.enc

# Visszafejtés
sops -d terraform.tfstate.enc > terraform.tfstate
```

**Fontos:** Csak a `.enc` fájlokat commitold!

## Troubleshooting

### Proxmox kapcsolat hiba

```bash
# Ellenőrizd a credentials-t
curl -k "https://proxmox:8006/api2/json/access/ticket" \
  -d "username=terraform@pam&password=xxx"
```

### VM nem bootol

```bash
# Proxmox console-on ellenőrizd a cloud-init logot
# VM-en: /var/log/cloud-init.log
```

### Secret manager hiba

```bash
# Bitwarden teszt
BWS_ACCESS_TOKEN=xxx bws secret list

# Infisical teszt
infisical export --token=xxx --projectId=xxx --env=prod
```

### Podman container nem indul

```bash
# SSH a VM-re és ellenőrizd
podman ps -a
podman logs apex-prod-server
```

## Több környezet

```bash
# Dev környezet
make plan ENV=dev
make apply ENV=dev

# Staging
make plan ENV=staging
make apply ENV=staging
```

## Biztonsági megjegyzések

1. **Soha ne commitold:**
   - `terraform.tfvars`
   - `terraform.tfstate`
   - Age private key

2. **Mindig titkosítsd** a state-et commit előtt

3. **Minimális Proxmox jogosultságok:**
   - VM.Allocate
   - VM.Config.*
   - Datastore.AllocateSpace
   - SDN.Use (ha SDN-t használsz)

4. **SSH kulcs rotáció** rendszeresen

5. **Secret manager token** lejárati ideje
