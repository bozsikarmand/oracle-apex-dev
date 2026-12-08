# Scripts Könyvtár

Oracle Database 26ai kezeléshez és üzemeltetéshez készült szkriptek gyűjteménye.

**[English version](README.md)**

---

## 🚀 Gyors Kezdés Új Fejlesztőknek

### Előfeltételek

- **Docker** (24.0+) vagy **Podman** (4.0+)
- **Git**
- **8GB+ RAM** (ajánlott: 16GB)
- **20GB+ szabad tárhely**

### 1. Projekt klónozása

```bash
git clone https://gitlab.com/your-username/oracle-apex-dev.git
cd oracle-apex-dev
```

### 2. Környezet konfigurálása

```bash
# Másold le a példa .env fájlt
cp .env.example .env

# Szerkeszd és állítsd be a jelszavakat (KÖTELEZŐ!)
nano .env   # vagy: code .env

# Fontos változók:
# - ENV_DB_PASSWORD: Oracle DB jelszó (min. 12 karakter)
# - ENV_APEX_ADMIN_PASSWORD: APEX admin jelszó
# - ENV_APEX_ADMIN_EMAIL: APEX admin email
```

**Jelszó szabályok:**
- 12-30 karakter
- Nagybetű + kisbetű + szám + speciális karakter
- **Tiltott karakterek:** `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- **Használható speciális:** `~ - _ + =`

### 3. Oracle Database kép beszerzése

**A) Oracle Container Registry (leggyorsabb, ajánlott):**
```bash
# Bejelentkezés az Oracle registry-be (ingyenes Oracle fiók kell)
docker login container-registry.oracle.com

# A kép automatikusan letöltődik az első indításkor
```
> Regisztráció: https://container-registry.oracle.com - fogadd el a license-t a "Database" szekció alatt.

**B) Saját build Oracle hivatalos forrásból (audit/compliance):**
```bash
# Ez klónozza az Oracle docker-images repót és buildel
./src/scripts/setup/build-oracle-official.sh

# Majd állítsd be a .env fájlban:
# ENV_DB_SOURCE=oracle-github
# ENV_DB_IMAGE=oracle-db-official:26ai-free
```

### 4. Konténerek indítása

```bash
# Docker használata
docker compose up -d

# VAGY Podman használata
podman-compose up -d
```

### 5. Várakozás az inicializálásra

Az első indítás **10-20 percet** vesz igénybe (APEX telepítés).

```bash
# Logok figyelése
docker compose logs -f

# Vagy csak a szerver logok
docker logs -f baw-server
```

**Sikeres indítás jelei:**
```
✓ APEX installation completed
✓ ORDS started on port 9443
✓ Health server running on port 3000
```

### 6. APEX elérése

Böngészőben nyisd meg: **https://localhost:9443/ords/apex**

**Első belépés:**
| Mező | Érték |
|------|-------|
| Workspace | `INTERNAL` |
| Username | `ADMIN` |
| Password | `.env` fájlban megadott `ENV_APEX_ADMIN_PASSWORD` |

### 7. Hasznos parancsok

```bash
# Konténerek állapota
docker compose ps

# Adatbázis kapcsolat SQLcl-lel
docker exec -it baw-server sqlcl

# Adatbázis kapcsolat SQL*Plus-szal
docker exec -it baw-server sqlplus

# Health check
docker exec -it baw-server healthcheck

# Logok megtekintése
docker compose logs -f baw-server

# Leállítás
docker compose down

# Teljes újraindítás (adatok törlése nélkül)
docker compose down && docker compose up -d

# Teljes reset (ADATOK TÖRLÉSÉVEL!)
docker compose down -v && docker compose up -d
```

### Hibaelhárítás

| Probléma | Megoldás |
|----------|----------|
| "Port already in use" | `sudo lsof -i :1521` és állítsd le a foglalt szolgáltatást |
| APEX nem elérhető | Várj még néhány percet, nézd a logokat |
| "ORA-" hibák | Ellenőrizd a jelszó szabályokat a `.env` fájlban |
| Lassú indulás | Első alkalommal normális, utána gyorsabb |

### További dokumentáció

- **Fő README (angol):** [README.md](../../README.md)
- **Fő README (magyar):** [README.hu.md](../../README.hu.md)
- **Éles telepítés:** [docs/hu/PRODUCTION_DEPLOYMENT.md](../../docs/hu/PRODUCTION_DEPLOYMENT.md)
- **Proxmox telepítés:** [docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md](../../docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md)

---

## 📁 Könyvtárstruktúra

```
src/scripts/
├── bin/                    # Fordított binárisok és segédprogramok
│   ├── backbone/          # Alaprendszer segédprogramok
│   └── common/            # Közös megosztott binárisok
│
├── cli/                    # Felhasználói parancssori eszközök
│   ├── sqlcl-connect.sh   # SQLcl adatbázis kapcsolat
│   └── sqlplus-connect.sh # SQL*Plus adatbázis kapcsolat
│
├── setup/                  # Telepítési és beállítási szkriptek
│   ├── docker-refresh.sh  # Docker környezet frissítés
│   └── npm-refresh.sh     # NPM függőségek frissítés
│
├── oracle/                 # Oracle-specifikus szkriptek
│   ├── admin/             # Adminisztrációs feladatok
│   │   └── healthcheck.sh # Rendszer állapot figyelés
│   │
│   ├── apex/              # Oracle APEX kezelés
│   │   ├── install.sh    # APEX telepítés
│   │   ├── uninstall.sh  # APEX eltávolítás
│   │   ├── start.sh      # ORDS indítás APEX-hez
│   │   ├── stop.sh       # ORDS leállítás
│   │   └── README.md     # APEX dokumentáció
│   │
│   ├── mcp/               # Model Context Protocol
│   │   ├── start.sh      # MCP szerver indítás
│   │   ├── setup-connection.sh
│   │   ├── docs/         # MCP dokumentáció
│   │   └── ...
│   │
│   └── database/          # Adatbázis műveletek (jövőbeli)
│
├── utils/                  # Megosztott segédprogramok (DRY elv)
│   ├── colors.sh          # Szín definíciók
│   ├── banner.sh          # Banner nyomtatás
│   └── logging.sh         # Naplózási funkciók
│
├── ci/                     # CI/CD szkriptek (jövőbeli)
├── docker/                 # Docker segédprogramok (jövőbeli)
└── experimental/           # Kísérleti/archivált szkriptek
    └── README.md          # Kísérleti szkriptek figyelmeztetés
```

## 🚀 Szkript Gyors Referencia

### CLI Eszközök
```bash
# Kapcsolódás SQLcl-lel
docker exec -it baw-server sqlcl

# Kapcsolódás SQL*Plus-szal
docker exec -it baw-server sqlplus
```

### Admin Eszközök
```bash
# Health check futtatása
docker exec -it baw-server healthcheck
```

### APEX Kezelés
```bash
# APEX telepítés
docker exec -it baw-server install-apex

# APEX (ORDS) indítás
docker exec -it baw-server apex-start

# APEX leállítás
docker exec -it baw-server apex-stop
```

### Oracle Database Kép Build Forrásból
```bash
# Oracle hivatalos docker-images repo klónozása és build
./src/scripts/setup/build-oracle-official.sh

# Specifikus verzió build
./src/scripts/setup/build-oracle-official.sh --version 26ai
./src/scripts/setup/build-oracle-official.sh --version 21c

# Elérhető Dockerfile-ok megtekintése build előtt
./src/scripts/setup/build-oracle-official.sh --info
```

Ez a szkript klónozza az [oracle/docker-images](https://github.com/oracle/docker-images) repót a `.oracle-docker-images/` mappába (gitignore-ban) és az Oracle hivatalos Dockerfile-jait használva buildeli az adatbázis képet.

### MCP Szerver
```bash
# MCP szerver indítása
docker exec -it baw-server start-mcp
```

## 📝 Elnevezési Konvenciók

### Fájlok
- **Szkriptek**: `action-noun.sh` (pl. `install.sh`, `start.sh`)
- **Segédprogramok**: `noun.sh` (pl. `colors.sh`, `logging.sh`)
- **Prefix-ek eltávolítva**: Kontextus a könyvtár nevéből (nincs több `apex-*`, `mcp-*`)

### Könyvtárak
- **Kisbetűs**: Minden könyvtárnév
- **Kötőjeles**: Többszavas könyvtárak (pl. `oracle-admin`)
- **Lapos struktúra**: Mély beágyazás kerülése (max 3 szint)

## 🛠️ Fejlesztési Irányelvek

### Megosztott Segédprogramok Használata

```bash
#!/bin/bash
# Megosztott segédprogramok betöltése
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../utils/colors.sh"
source "$SCRIPT_DIR/../utils/logging.sh"
source "$SCRIPT_DIR/../utils/banner.sh"

# Naplózási funkciók használata
log_info "Folyamat indítása..."
log_success "Sikeresen befejezve!"
log_error "Valami hiba történt"

# Banner használata
print_baw_banner "Szkript Címe"
```

### Új Szkriptek Hozzáadása

1. **Válaszd ki a megfelelő helyet** a cél alapján
2. **Használd a megosztott segédprogramokat** (colors, logging, banner)
3. **Add hozzá a futtatási jogot**: `chmod +x script.sh`
4. **Frissítsd a Dockerfile-t** ha szükséges Docker integrációhoz
5. **Dokumentáld a README-ben** ha felhasználói eszköz

## 📚 Dokumentáció

- **APEX**: Lásd `oracle/apex/README.md`
- **MCP**: Lásd `oracle/mcp/docs/`
- **Kísérleti**: Lásd `experimental/README.md`

## ⚠️ Fontos Megjegyzések

- **Ne módosítsd** az `experimental/` mappában lévő fájlokat - archívak
- **Használd a megosztott segédprogramokat** a kód duplikáció elkerüléséhez
- **Tartsd laposnak a struktúrát** - kerüld a mély beágyazást
- **Frissítsd a Dockerfile-t** új production szkriptek hozzáadásakor

## 🔗 Kapcsolódó Fájlok

- `Dockerfile` - Szkript telepítési konfiguráció
- `.gitignore` - Kizárt könyvtárak és fájlok
- `docker-compose.yml` - Környezeti konfiguráció

## 📦 Külső Függőségek (Gitignore-ban)

### `.oracle-docker-images/`

Oracle hivatalos Docker image build szkriptek. **Nincs a gitben** - igény szerint klónozott.

**Beállítás:**
```bash
# Automatikus (ajánlott) - build közben klónozott
./src/scripts/setup/build-oracle-official.sh

# Manuális klónozás
git clone --depth 1 https://github.com/oracle/docker-images.git .oracle-docker-images
```

**Miért van gitignore-ban:**
- Nagy repository (~500MB)
- Külső függőség - Oracle karbantartja
- Gyakran változik - mindig a legújabbat kapd
- Binárisokat és nagy fájlokat tartalmaz

**Mit biztosít:**
- Hivatalos Dockerfile-ok Oracle Database-hez (Free, XE, EE, SE2)
- Build szkriptek Oracle karbantartással
- Teljes átláthatóság vállalati megfelelőséghez

---

**baw Labs fejlesztés**
