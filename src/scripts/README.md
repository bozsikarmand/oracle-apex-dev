# Scripts Directory

Organized collection of scripts for Oracle Database 26ai management and operations.

---

## 🚀 Gyors Kezdés Új Fejlesztőknek / Getting Started for New Developers

### Előfeltételek / Prerequisites

- **Docker** (24.0+) vagy **Podman** (4.0+)
- **Git**
- **8GB+ RAM** (ajánlott: 16GB)
- **20GB+ szabad tárhely**

### 1. Projekt klónozása / Clone the Project

```bash
git clone https://gitlab.com/your-username/oracle-apex-dev.git
cd oracle-apex-dev
```

### 2. Környezet konfigurálása / Configure Environment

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
- **Használható:** `~ - _ + =`

### 3. Oracle Database kép beszerzése / Get Oracle Database Image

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

### 4. Konténerek indítása / Start Containers

```bash
# Docker használata
docker compose up -d

# VAGY Podman használata
podman-compose up -d
```

### 5. Várakozás az inicializálásra / Wait for Initialization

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

### 6. APEX elérése / Access APEX

Böngészőben nyisd meg: **https://localhost:9443/ords/apex**

**Első belépés:**
| Mező | Érték |
|------|-------|
| Workspace | `INTERNAL` |
| Username | `ADMIN` |
| Password | `.env` fájlban megadott `ENV_APEX_ADMIN_PASSWORD` |

### 7. Hasznos parancsok / Useful Commands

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

### Hibaelhárítás / Troubleshooting

| Probléma | Megoldás |
|----------|----------|
| "Port already in use" | `sudo lsof -i :1521` és állítsd le a foglalt szolgáltatást |
| APEX nem elérhető | Várj még néhány percet, nézd a logokat |
| "ORA-" hibák | Ellenőrizd a jelszó szabályokat a `.env` fájlban |
| Lassú indulás | Első alkalommal normális, utána gyorsabb |

### További dokumentáció / More Documentation

- **Fő README:** [README.md](../../README.md) (angol)
- **Magyar README:** [README_HU.md](../../README_HU.md)
- **Proxmox telepítés:** [docs/PROXMOX_DEPLOYMENT_GUIDE.md](../../docs/PROXMOX_DEPLOYMENT_GUIDE.md)
- **APEX scriptek:** [oracle/apex/README.md](oracle/apex/README.md)

---

## 📁 Directory Structure

```
src/scripts/
├── bin/                    # Compiled binaries and utilities
│   ├── backbone/          # Core system utilities
│   └── common/            # Common shared binaries
│
├── cli/                    # User-facing command-line tools
│   ├── sqlcl-connect.sh   # SQLcl database connection
│   └── sqlplus-connect.sh # SQL*Plus database connection
│
├── setup/                  # Installation and setup scripts
│   ├── docker-refresh.sh  # Docker environment refresh
│   └── npm-refresh.sh     # NPM dependencies refresh
│
├── oracle/                 # Oracle-specific scripts
│   ├── admin/             # Administrative tasks
│   │   └── healthcheck.sh # System health monitoring
│   │
│   ├── apex/              # Oracle APEX management
│   │   ├── install.sh    # APEX installation
│   │   ├── uninstall.sh  # APEX removal
│   │   ├── start.sh      # Start ORDS for APEX
│   │   ├── stop.sh       # Stop ORDS
│   │   └── README.md     # APEX documentation
│   │
│   ├── mcp/               # Model Context Protocol
│   │   ├── start.sh      # Start MCP server
│   │   ├── setup-connection.sh
│   │   ├── docs/         # MCP documentation
│   │   └── ...
│   │
│   └── database/          # Database operations (future)
│
├── utils/                  # Shared utilities (DRY principle)
│   ├── colors.sh          # Color definitions
│   ├── banner.sh          # Banner printing
│   └── logging.sh         # Logging functions
│
├── ci/                     # CI/CD scripts (future)
├── docker/                 # Docker utilities (future)
└── experimental/           # Experimental/archived scripts
    └── README.md          # Experimental scripts warning
```

## 🚀 Quick Start

### CLI Tools
```bash
# Connect with SQLcl
docker exec -it baw-server sqlcl

# Connect with SQL*Plus
docker exec -it baw-server sqlplus
```

### Admin Tools
```bash
# Run health check
docker exec -it baw-server healthcheck
```

### APEX Management
```bash
# Install APEX
docker exec -it baw-server install-apex

# Start APEX (ORDS)
docker exec -it baw-server apex-start

# Stop APEX
docker exec -it baw-server apex-stop
```

### Build Oracle Database Image from Source
```bash
# Clone Oracle's official docker-images repo and build
./src/scripts/setup/build-oracle-official.sh

# Build specific version
./src/scripts/setup/build-oracle-official.sh --version 26ai
./src/scripts/setup/build-oracle-official.sh --version 21c

# Show available Dockerfiles before building
./src/scripts/setup/build-oracle-official.sh --info
```

This script clones [oracle/docker-images](https://github.com/oracle/docker-images) to `.oracle-docker-images/` (gitignored) and builds the database image using Oracle's official Dockerfiles.

### MCP Server
```bash
# Start MCP server
docker exec -it baw-server start-mcp
```

## 📝 Naming Conventions

### Files
- **Scripts**: `action-noun.sh` (e.g., `install.sh`, `start.sh`)
- **Utilities**: `noun.sh` (e.g., `colors.sh`, `logging.sh`)
- **Prefixes removed**: Context from directory name (no more `apex-*`, `mcp-*`)

### Directories
- **Lowercase**: All directory names
- **Hyphenated**: Multi-word directories (e.g., `oracle-admin`)
- **Flat structure**: Avoid deep nesting (max 3 levels)

## 🛠️ Development Guidelines

### Using Shared Utilities

```bash
#!/bin/bash
# Source shared utilities
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../utils/colors.sh"
source "$SCRIPT_DIR/../utils/logging.sh"
source "$SCRIPT_DIR/../utils/banner.sh"

# Use logging functions
log_info "Starting process..."
log_success "Completed successfully!"
log_error "Something went wrong"

# Use banner
print_baw_banner "Your Script Title"
```

### Adding New Scripts

1. **Choose correct location** based on purpose
2. **Use shared utilities** (colors, logging, banner)
3. **Add executable permission**: `chmod +x script.sh`
4. **Update Dockerfile** if needed for Docker integration
5. **Document in README** if it's a user-facing tool

## 📚 Documentation

- **APEX**: See `oracle/apex/README.md`
- **MCP**: See `oracle/mcp/docs/`
- **Experimental**: See `experimental/README.md`

## ⚠️ Important Notes

- **Don't modify** files in `experimental/` - they're archived
- **Use shared utilities** to avoid code duplication
- **Keep structure flat** - avoid deep nesting
- **Update Dockerfile** when adding new production scripts

## 🔗 Related Files

- `Dockerfile` - Script deployment configuration
- `.gitignore` - Excluded directories and files
- `docker-compose.yml` - Environment configuration

## 📦 External Dependencies (Gitignored)

### `.oracle-docker-images/`

Oracle's official Docker image build scripts. **Not included in git** - cloned on demand.

**Setup:**
```bash
# Automatic (recommended) - cloned during build
./src/scripts/setup/build-oracle-official.sh

# Manual clone
git clone --depth 1 https://github.com/oracle/docker-images.git .oracle-docker-images
```

**Why gitignored:**
- Large repository (~500MB)
- External dependency - Oracle maintains it
- Changes frequently - always get latest
- Contains binaries and large files

**What it provides:**
- Official Dockerfiles for Oracle Database (Free, XE, EE, SE2)
- Build scripts maintained by Oracle
- Full transparency for corporate compliance

---

**Developed by baw Labs** 🚀
Code with love ❤️ in Egypt
