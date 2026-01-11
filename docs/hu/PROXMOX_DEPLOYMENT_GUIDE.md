# Oracle APEX Proxmox Production Deployment - Teljes Útmutató

**[English version](../en/PROXMOX_DEPLOYMENT_GUIDE.md)**

Ez az útmutató lépésről lépésre végigvezet az Oracle APEX automatikus telepítésén Proxmox virtualizációs környezetben OpenTofu (Terraform) segítségével.

---

## Előfeltételek

- Proxmox VE 8.x szerver
- Lokális gép Linux-szal (Fedora/RHEL/Ubuntu)
- Bitwarden fiók (Secrets Manager)
- Cloudflare fiók (domain kezelés és Tunnel)
- SSH kulcspár

---

## 1. LÉPÉS: Eszközök telepítése a lokális gépre

```bash
# Fedora/RHEL
sudo dnf install -y opentofu sops age

# Ubuntu/Debian
# OpenTofu: https://opentofu.org/docs/intro/install/
# sudo apt install sops age

# Ellenőrzés
tofu --version    # >= 1.6.0
sops --version    # >= 3.8.0
age --version     # >= 1.0.0
```

---

## 2. LÉPÉS: Proxmox API Token létrehozása

A Proxmox webes felületen (`https://<proxmox-ip>:8006`):

### 2.1 User létrehozása (opcionális)

1. **Datacenter → Permissions → Users**
2. Kattints "Add"
3. User name: `terraform`
4. Realm: `pam`
5. Jelszó megadása

### 2.2 API Token létrehozása

1. **Datacenter → Permissions → API Tokens**
2. Kattints "Add"
3. User: `terraform@pam` (vagy `root@pam`)
4. Token ID: `terraform-token`
5. **Privilege Separation: KIKAPCSOLVA** (fontos!)
6. Kattints "Add"

### 2.3 Jegyezd fel az adatokat

- **Token ID:** `terraform@pam!terraform-token`
- **Secret:** `xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx` (csak egyszer jelenik meg!)

### 2.4 Jogosultságok beállítása (ha külön user)

1. **Datacenter → Permissions → Add → User Permission**
2. Path: `/`
3. User: `terraform@pam`
4. Role: `Administrator` (vagy custom role minimális jogokkal)

**Minimális jogosultságok custom role-hoz:**
- VM.Allocate
- VM.Config.*
- VM.Monitor
- VM.Audit
- Datastore.AllocateSpace
- Datastore.Audit
- Sys.Modify (cloud-init-hez)

---

## 3. LÉPÉS: Cloud-init VM Template készítése Proxmoxon

SSH-zz be a Proxmox szerverre és futtasd:

```bash
# Rocky Linux 10 letöltése
cd /var/lib/vz/template/iso/
wget https://dl.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2

# VM létrehozása a template-hez (ID: 9000)
qm create 9000 --name "rocky-10-cloud" --memory 2048 --cores 2 --net0 virtio,bridge=vmbr0

# Disk importálása
qm importdisk 9000 Rocky-10-GenericCloud-Base.latest.x86_64.qcow2 local-lvm

# VM konfigurálása
qm set 9000 --scsihw virtio-scsi-pci --scsi0 local-lvm:vm-9000-disk-0
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot c --bootdisk scsi0
qm set 9000 --serial0 socket --vga serial0
qm set 9000 --agent enabled=1

# Template-té alakítás
qm template 9000

echo "Template kész: rocky-10-cloud (ID: 9000)"
```

**Alternatíva AlmaLinux 10-zel:**

```bash
wget https://repo.almalinux.org/almalinux/10/cloud/x86_64/images/AlmaLinux-10-GenericCloud-latest.x86_64.qcow2
# Ugyanazok a lépések, csak a fájlnév változik
```

---

## 4. LÉPÉS: Bitwarden Secrets Manager beállítása

### 4.1 Bitwarden Secrets Manager aktiválása

1. Nyisd meg: `https://vault.bitwarden.com`
2. Menj: **Organizations → Secrets Manager**
3. Aktiváld ha még nincs

### 4.2 Projekt létrehozása

1. **Projects → New Project**
2. Név: `oracle-apex-prod`
3. Mentés után jegyezd fel a **Project ID**-t (URL-ből vagy részleteknél)

### 4.3 Secretek létrehozása

Hozd létre a következő secreteket a projekten belül:

| Secret neve | Leírás | Kötelező |
|------------|--------|----------|
| `oracle_db_password` | Oracle DB SYS/SYSTEM jelszó | Igen |
| `oracle_apex_admin_password` | APEX ADMIN felhasználó jelszava | Igen |
| `oracle_apex_public_user_password` | APEX_PUBLIC_USER jelszó | Nem* |
| `oracle_apex_listener_password` | APEX_LISTENER jelszó | Nem* |
| `oracle_apex_rest_public_user_password` | APEX_REST_PUBLIC_USER jelszó | Nem* |

*Ha nem adod meg, az `oracle_apex_admin_password` értékét használja.

**Jelszó követelmények:**
- 12-30 karakter hosszú
- Tartalmazzon: nagybetűt, kisbetűt, számot, speciális karaktert
- **TILTOTT karakterek:** `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- **Használható speciális karakterek:** `~ - _ + =`

**Példa megfelelő jelszóra:** `Ora2025~SecureDB_Pass`

### 4.4 Machine Account létrehozása

1. **Machine Accounts → New Machine Account**
2. Név: `terraform-provisioner`
3. **Access → Add Access**
4. Válaszd ki: `oracle-apex-prod` projektet
5. Permission: **Read**

### 4.5 Access Token generálása

1. Nyisd meg a létrehozott Machine Account-ot
2. **Access Tokens → Create Access Token**
3. Név: `terraform-token`
4. Expiration: válassz megfelelő lejáratot
5. **FONTOS:** Másold ki és mentsd el biztonságos helyre a tokent!

Token formátuma: `0.xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.xxxxxxxx...`

---

## 5. LÉPÉS: Cloudflare Tunnel létrehozása

### 5.1 Tunnel létrehozása

1. Nyisd meg: `https://dash.cloudflare.com`
2. Válaszd ki a domained
3. **Zero Trust → Networks → Tunnels**
4. **Create a tunnel**
5. Connector: **Cloudflared**
6. Tunnel név: `apex-prod`

### 5.2 Token mentése

A telepítési oldalon ("Install and run a connector") látni fogod:

```
cloudflared service install <TOKEN>
```

**Másold ki és mentsd el a TOKEN értéket!**

Formátuma: `eyJhIjoiNjk...` (hosszú base64 string)

### 5.3 Public Hostname konfigurálása

1. A tunnel beállításainál: **Public Hostnames → Add a public hostname**
2. Töltsd ki:
   - **Subdomain:** `apex` (vagy amit szeretnél)
   - **Domain:** `example.com` (a te domained)
   - **Type:** HTTPS
   - **URL:** `localhost:9443`

3. **Additional application settings:**
   - TLS → **No TLS Verify:** ON (mert self-signed cert lesz a VM-en)

4. Save hostname

**Végeredmény:** `https://apex.example.com` → a VM-en futó APEX

---

## 6. LÉPÉS: Age kulcs és SOPS konfiguráció

### 6.1 Age kulcs generálása

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform

# Kulcs generálása (létrehozza: ~/.config/sops/age/keys.txt)
make keygen
```

### 6.2 Publikus kulcs kinyerése

```bash
grep "public key:" ~/.config/sops/age/keys.txt
```

Kimenet példa:
```
# public key: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
```

### 6.3 SOPS konfiguráció frissítése

Szerkeszd a `.sops.yaml` fájlt:

```bash
nano .sops.yaml
```

Cseréld ki az age kulcsot a sajátodra:

```yaml
creation_rules:
  - path_regex: \.tfstate$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
  - path_regex: \.tfvars$
    age: age1ql3z7hjy54pw3hyww5ayyfg7zqgvc7w3j2elw8zmrj2kg5sfn9aqmcac8p
```

---

## 7. LÉPÉS: Terraform változók kitöltése

### 7.1 Fájl létrehozása

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform/environments/production

# Példa fájl másolása
cp ../../terraform.tfvars.example terraform.tfvars

# Szerkesztés
nano terraform.tfvars
```

### 7.2 Változók kitöltése

```hcl
#------------------------------------------------------------------------------
# PROXMOX KONFIGURÁCIÓ
#------------------------------------------------------------------------------
proxmox_api_url          = "https://192.168.1.10:8006/api2/json"  # Proxmox IP
proxmox_api_token_id     = "terraform@pam!terraform-token"
proxmox_api_token_secret = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"  # 2. lépésből
proxmox_node             = "pve"           # Proxmox node neve (Datacenter-ben látható)
proxmox_tls_insecure     = true            # true ha self-signed cert

#------------------------------------------------------------------------------
# VM KONFIGURÁCIÓ
#------------------------------------------------------------------------------
vm_hostname      = "apex-prod"
vm_template_name = "rocky-10-cloud"        # 3. lépésben létrehozott template neve
vm_id            = 0                        # 0 = automatikus ID
vm_cpu_cores     = 8                        # Ajánlott: min. 4, ideális: 8
vm_memory_mb     = 16384                    # 16GB RAM (min. 8GB)
vm_disk_size     = "100G"                   # Min. 50GB ajánlott
vm_storage_pool  = "local-lvm"              # Proxmox storage pool

#------------------------------------------------------------------------------
# HÁLÓZAT
#------------------------------------------------------------------------------
network_bridge        = "vmbr0"             # Proxmox bridge neve
vm_ip_address         = "192.168.1.100/24"  # Szabad statikus IP a hálózaton
network_gateway       = "192.168.1.1"       # Router/gateway IP
dns_servers           = ["1.1.1.1", "8.8.8.8"]
internal_network_cidr = "192.168.1.0/24"    # SSH csak ebből a tartományból

#------------------------------------------------------------------------------
# SSH KONFIGURÁCIÓ
#------------------------------------------------------------------------------
admin_username       = "apex"
ssh_public_key       = "ssh-ed25519 AAAA... user@hostname"  # ~/.ssh/id_ed25519.pub tartalma
ssh_private_key_path = "~/.ssh/id_ed25519"

#------------------------------------------------------------------------------
# BITWARDEN SECRETS MANAGER
#------------------------------------------------------------------------------
secrets_provider = "bitwarden"
bws_access_token = "0.xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx.xxxxxx..."  # 4. lépésből
bws_project_id   = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"              # 4. lépésből
bws_api_url      = ""  # Üres = Bitwarden cloud, vagy Vaultwarden URL

#------------------------------------------------------------------------------
# ALKALMAZÁS KONFIGURÁCIÓ
#------------------------------------------------------------------------------
project_git_repo        = "https://github.com/your-username/oracle-apex-dev.git"
project_git_branch      = "main"
deploy_path             = "/opt/oracle-apex"
apex_domain             = "apex.example.com"    # 5. lépésben beállított domain
apex_admin_email        = "admin@example.com"
cloudflare_tunnel_token = "eyJhIjoiNjk..."      # 5. lépésből

#------------------------------------------------------------------------------
# REGIONÁLIS BEÁLLÍTÁSOK
#------------------------------------------------------------------------------
timezone = "Europe/Budapest"
```

---

## 8. LÉPÉS: Deployment futtatása

### 8.1 Inicializálás

```bash
cd /path/to/oracle-apex-dev/infrastructure/terraform

# Provider-ek és modulok letöltése
make init
```

### 8.2 Terv megtekintése

```bash
make plan
```

Ez megmutatja, mit fog létrehozni a Terraform:
- 1 VM Proxmoxon
- Cloud-init konfiguráció
- Provisioner scriptek futtatása

### 8.3 Telepítés indítása

```bash
make apply
```

Kérdésre válaszolj: `yes`

### 8.4 Várakozás

A teljes folyamat **15-30 percig** tarthat:

1. VM létrehozása Proxmoxon (~2 perc)
2. Cloud-init futása, security hardening (~3 perc)
3. Podman telepítése (~2 perc)
4. Secretek lekérése Bitwardenből (~1 perc)
5. Oracle Database container indítása (~5-10 perc)
6. APEX telepítése az adatbázisba (~5 perc)
7. ORDS/Tomcat indítása (~2 perc)
8. Cloudflare Tunnel csatlakozás (~1 perc)

---

## 9. LÉPÉS: Ellenőrzés és első belépés

### 9.1 SSH kapcsolat a VM-hez

```bash
# Makefile-ból
make ssh

# Vagy közvetlenül
ssh apex@192.168.1.100
```

### 9.2 Containerek ellenőrzése

```bash
# A VM-en
podman ps

# Várt kimenet:
# CONTAINER ID  IMAGE                           STATUS         NAMES
# xxxx          oracle-database-free:26ai       Up X minutes   apex-prod-database
# xxxx          oracle-apex-server:latest       Up X minutes   apex-prod-server
# xxxx          traefik:v3.3.6                  Up X minutes   apex-prod-traefik
# xxxx          cloudflare/cloudflared:latest   Up X minutes   apex-prod-tunnel
```

### 9.3 Logok megtekintése

```bash
# Database logok
podman logs apex-prod-database

# ORDS/Server logok
podman logs apex-prod-server

# Tunnel logok
podman logs apex-prod-tunnel
```

### 9.4 APEX elérése

Böngészőben nyisd meg:

```
https://apex.example.com/ords/apex
```

**Első belépés:**
- Workspace: `INTERNAL`
- Username: `ADMIN`
- Password: A Bitwardenben megadott `oracle_apex_admin_password`

---

## 10. Hasznos parancsok

### Makefile parancsok

```bash
make help      # Összes parancs listája
make init      # Terraform inicializálás
make plan      # Terv megtekintése
make apply     # Telepítés/frissítés
make destroy   # VM törlése (FIGYELEM!)
make ssh       # SSH kapcsolat a VM-hez
make encrypt   # State fájl titkosítása
make decrypt   # State fájl visszafejtése
make fmt       # Terraform fájlok formázása
make validate  # Konfiguráció validálása
```

### VM-en futtatható parancsok

```bash
# Container státusz
podman ps -a

# Container újraindítása
podman restart apex-prod-server

# APEX újratelepítése
cd /opt/oracle-apex
podman-compose -f deploy/docker/docker-compose.prod.yml down
podman-compose -f deploy/docker/docker-compose.prod.yml up -d

# Secretek listázása
podman secret ls
```

---

## Hibaelhárítás

### Proxmox kapcsolat hiba

```bash
# API teszt
curl -k "https://PROXMOX_IP:8006/api2/json/version" \
  -H "Authorization: PVEAPIToken=terraform@pam!terraform-token=SECRET"
```

### VM nem bootol

1. Proxmox webes felületen nyisd meg a VM console-t
2. Ellenőrizd: `/var/log/cloud-init.log`

### Bitwarden kapcsolat hiba

```bash
# Lokális teszt
export BWS_ACCESS_TOKEN="0.xxxxx..."
bws secret list
```

### Container nem indul

```bash
# VM-en
podman logs apex-prod-database
podman logs apex-prod-server

# Gyakori ok: kevés RAM vagy disk space
df -h
free -h
```

### APEX nem elérhető

```bash
# VM-en ellenőrizd a Tunnel-t
podman logs apex-prod-tunnel

# Cloudflare dashboard-on: Zero Trust → Tunnels
# Státusz: HEALTHY kell legyen
```

---

## Biztonsági megjegyzések

1. **Soha ne commitold verziókezelőbe:**
   - `terraform.tfvars` (érzékeny adatok)
   - `terraform.tfstate` (jelszavak plain text-ben)
   - `~/.config/sops/age/keys.txt` (privát kulcs)

2. **Mindig titkosítsd a state fájlt commit előtt:**
   ```bash
   make encrypt
   ```

3. **Rendszeres biztonsági frissítések:**
   - A VM automatikusan telepíti a security update-eket
   - Container image-ek frissítése: `podman pull` majd újraindítás

4. **SSH kulcs és token rotáció:**
   - SSH kulcsok: évente
   - Bitwarden token: lejárat szerint
   - Cloudflare tunnel token: szükség szerint

---

## Összefoglaló checklist

| # | Feladat | Parancs/Hely |
|---|---------|--------------|
| 1 | OpenTofu, SOPS, age telepítve | `tofu --version` |
| 2 | Proxmox API token létrehozva | Proxmox UI |
| 3 | Cloud-init template kész | `qm list \| grep cloud` |
| 4 | Bitwarden secretek létrehozva | Bitwarden Secrets Manager |
| 5 | Cloudflare Tunnel beállítva | Cloudflare Zero Trust |
| 6 | Age kulcs generálva | `~/.config/sops/age/keys.txt` |
| 7 | .sops.yaml frissítve | `.sops.yaml` |
| 8 | terraform.tfvars kitöltve | `environments/production/` |
| 9 | `make apply` sikeres | Terminal output |
| 10 | APEX elérhető | `https://apex.example.com` |

---

## Támogatás

Ha problémába ütközöl:

1. Ellenőrizd a logokat (`podman logs`)
2. Nézd át a Terraform outputot
3. Lásd a Hibaelhárítás szekciót
4. GitHub Issues: https://github.com/your-repo/oracle-apex-dev/issues
