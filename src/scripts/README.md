# Scripts Directory

Organized collection of scripts for Oracle Database 26ai management and operations.

**[Magyar verzió / Hungarian version](README_HU.md)**

---

## 🚀 Quick Start for New Developers

### Prerequisites

- **Docker** (24.0+) or **Podman** (4.0+)
- **Git**
- **8GB+ RAM** (recommended: 16GB)
- **20GB+ free disk space**

### 1. Clone the Project

```bash
git clone https://gitlab.com/your-username/oracle-apex-dev.git
cd oracle-apex-dev
```

### 2. Configure Environment

```bash
# Copy the example .env file
cp .env.example .env

# Edit and set passwords (REQUIRED!)
nano .env   # or: code .env

# Important variables:
# - ENV_DB_PASSWORD: Oracle DB password (min. 12 characters)
# - ENV_APEX_ADMIN_PASSWORD: APEX admin password
# - ENV_APEX_ADMIN_EMAIL: APEX admin email
```

**Password rules:**
- 12-30 characters
- Uppercase + lowercase + number + special character
- **Forbidden characters:** `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- **Allowed special:** `~ - _ + =`

### 3. Get Oracle Database Image

**A) Oracle Container Registry (fastest, recommended):**
```bash
# Login to Oracle registry (free Oracle account required)
docker login container-registry.oracle.com

# Image will be automatically pulled on first start
```
> Register at: https://container-registry.oracle.com - accept the license under "Database" section.

**B) Build from Oracle official source (audit/compliance):**
```bash
# This clones Oracle docker-images repo and builds
./src/scripts/setup/build-oracle-official.sh

# Then set in .env file:
# ENV_DB_SOURCE=oracle-github
# ENV_DB_IMAGE=oracle-db-official:26ai-free
```

### 4. Start Containers

```bash
# Using Docker
docker compose up -d

# OR using Podman
podman-compose up -d
```

### 5. Wait for Initialization

First startup takes **10-20 minutes** (APEX installation).

```bash
# Watch logs
docker compose logs -f

# Or just server logs
docker logs -f baw-server
```

**Signs of successful startup:**
```
✓ APEX installation completed
✓ ORDS started on port 9443
✓ Health server running on port 3000
```

### 6. Access APEX

Open in browser: **https://localhost:9443/ords/apex**

**First login:**
| Field | Value |
|-------|-------|
| Workspace | `INTERNAL` |
| Username | `ADMIN` |
| Password | `ENV_APEX_ADMIN_PASSWORD` from `.env` file |

### 7. Useful Commands

```bash
# Container status
docker compose ps

# Connect with SQLcl
docker exec -it baw-server sqlcl

# Connect with SQL*Plus
docker exec -it baw-server sqlplus

# Health check
docker exec -it baw-server healthcheck

# View logs
docker compose logs -f baw-server

# Stop
docker compose down

# Full restart (without data loss)
docker compose down && docker compose up -d

# Full reset (DATA WILL BE DELETED!)
docker compose down -v && docker compose up -d
```

### Troubleshooting

| Problem | Solution |
|---------|----------|
| "Port already in use" | `sudo lsof -i :1521` and stop the blocking service |
| APEX not accessible | Wait a few more minutes, check logs |
| "ORA-" errors | Check password rules in `.env` file |
| Slow startup | Normal on first run, faster afterwards |

### More Documentation

- **Main README:** [README.md](../../README.md)
- **Hungarian README:** [README_HU.md](../../README_HU.md)
- **Production Deployment:** [docs/en/PRODUCTION_DEPLOYMENT.md](../../docs/en/PRODUCTION_DEPLOYMENT.md)
- **Proxmox Deployment:** [docs/en/PROXMOX_DEPLOYMENT_GUIDE.md](../../docs/en/PROXMOX_DEPLOYMENT_GUIDE.md)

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

## 🚀 Script Quick Reference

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

**Developed by baw Labs**
