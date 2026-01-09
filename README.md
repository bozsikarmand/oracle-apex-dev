# 🚀 Oracle Sandbox – Developer Environment

<div align="center">

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Oracle](https://img.shields.io/badge/Oracle-26ai_Free-F80000?style=flat&logo=oracle&logoColor=white)
[![Database](https://img.shields.io/badge/Oracle%20AI%20DB-26ai-blue.svg)](https://www.oracle.com/database/free/)
![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=flat&logo=docker&logoColor=white)
[![APEX](https://img.shields.io/badge/APEX-24.2-red.svg)](https://apex.oracle.com)
[![ORDS](https://img.shields.io/badge/ORDS-25.4-success.svg)](https://www.oracle.com/database/technologies/appdev/rest.html)
[![SQLcl](https://img.shields.io/badge/SQLcl-25.4-blueviolet.svg)](https://www.oracle.com/database/sqldeveloper/technologies/sqlcl/)
[![Made with Love](https://img.shields.io/badge/Made%20with-%E2%9D%A4%EF%B8%8F-red.svg)](https://github.com/bozsikarmand)

**English** | **[Magyar](README_HU.md)**

</div>

<br>

# Overview

The **Oracle AI Database 26ai Free - Developer Environment** offers a clean, fully containerized development stack designed for modern application development, in-depth technical learning, and hands-on exploration of Oracle's latest AI-powered capabilities. By combining **Oracle Database 26ai Free**, **APEX 24.2**, **ORDS 25.4**, and **SQLcl** into a unified Docker-based environment, this setup simplifies installation. It provides a consistent, reproducible workspace across macOS, Linux, and Windows WSL2 environments.

This environment is specifically tailored for **PL/SQL developers**, **APEX builders**, **database administrators (DBAs)**, **architects**, **instructors**, and the broader **Oracle community**. It serves as a reliable and portable foundation for rapid prototyping, REST API development, workshops, and classroom training. Users can discover and test the latest features of Oracle Database 26ai, experiment with AI-enhanced SQL and application patterns, and build full-stack solutions all without requiring production-scale infrastructure.

Designed to facilitate learning through practical experience, this setup allows users to start instantly, iterate quickly, reset easily, and explore safely. With its isolated, predictable, and developer-friendly design, this environment **accelerates experimentation**, **promotes community adoption**, and **helps professionals** stay current with Oracle's evolving innovations. Whether you're showcasing **new features**, **teaching future Oracle developers**, **contributing to community knowledge**, or **building internal tools**, this environment provides a **fast**, **modern**, and **reliable** foundation for your projects.

<br>

> [!WARNING]
> **DEVELOPMENT AND TRAINING ENVIRONMENT ONLY**
> 
> This environment is intended solely for **development**, **testing**, **evaluation**, and **educational** purposes. It is not secured, hardened, or optimized for production workloads. For production-grade deployments, organizations should consult Oracle's official deployment guidelines and work with Oracle Support or certified Oracle partners to ensure appropriate architecture, security, and compliance.

<br>

# 📑 Table of Contents
- [Overview](#overview) 
- [Key Features](#key-features)
- [Use Cases](#use-cases)
- [Prerequisites](#prerequisites)
- [Getting Started](#getting-started)
- [Architecture](#architecture)
- [Built-in Tools & Scripts](#built-in-tools--scripts)
- [Documentation](https://github.com/baw/oracle-database/tree/main/src/docs)
- [Change Log / Release History](#change-log--release-history)
- [Contributors](#contributors)
- [License](#overview)

<br>

## Key Features

### Core Platform
- Oracle Database 26ai Free, preconfigured for local development
- APEX 24.2 + ORDS 25.4 fully integrated and ready to use
- SQLcl & SQL*Plus included for scripting, labs, and automation
- Clean Docker Compose setup (Database + Management Server)
- Compatible with Linux, macOS (Intel/ARM), and Windows WSL2

### Security & Secrets Management
- **Multi-provider secrets management**: Bitwarden, Vaultwarden, Infisical, or manual entry
- **Podman secrets integration** for secure credential storage
- **Safe password generator** with configurable policies
- **Context-aware password escaping** (URL, SQL, XML, Shell, JDBC)

### AI & Automation
- **MCP (Model Context Protocol) server** for AI/LLM database access (stdio-based, via docker exec)
- **Claude Code integration** with custom skills and agents
- Pre-built agents for security auditing and PL/SQL optimization

### Deployment Options
- **Standalone ORDS** with embedded Jetty server
- **Tomcat deployment** mode with HTTPS on port 9443
- Two-phase APEX installation (database + server containers)
- Automatic health monitoring on port 3000

<br>

## Use Cases

<br>

| Use Case | Description |
|----------|-------------|
| **Isolated Development and Testing Environment** | Reproducible, containerized Oracle instances that enable developers to test changes, isolate work streams, and keep clean project environments without impacting the local system. |
| **Technology Exploration and Feature Discovery** | A secure, isolated sandbox for exploring Oracle AI Database’s newest features, enhancements, and modern development workflows, enabling developers to learn through experimentation. |
| **Proof of Concept (POC)** | A flexible, temporary environment for creating prototypes, validating technical approaches, and showcasing Oracle AI Database capabilities without the complexity of a complete production infrastructure. |
| **APEX Application Development** | An all-in-one, low-code development platform featuring APEX 24.2, ORDS 25.4, and database services. Ideal for designing, testing, and deploying enterprise-level applications.|
| **Community, Collaboration, and Open Source** | A shared workspace that supports testing, collaborative projects, hackathons, knowledge exchange, and community-driven innovation within the Oracle ecosystem. |
| **Professional Training and Education** | A comprehensive, hands-on learning platform focusing on Oracle Database, SQL, PL/SQL, APEX, and Oracle REST Data Services (ORDS). Perfect for instructors, workshops, bootcamps, certification preparation, and Oracle community training projects.|

<br>

## Prerequisites

<br>

### 🖥️ Host System Requirements

| Resource             | Minimum                            | Recommended                 |
|-----------------     |------------------                  |-----------------------------|
| **Operating System** | -                                  | Linux, macOS, or Windows with WSL2 |
| **CPU**              | 2 cores (x86_64 or ARM64)          | 2+ cores (x86_64 or ARM64)  |
| **RAM**              | 4 GB                               | **8 GB or more**            |
| **Disk Space**       | 12 GB free                         | 20+ GB available disk space |
| **Swap Space**       | -                                  | 2 GB (or twice RAM)         |
| **Docker Engine**    | -                                  | 24.0.0 or later             |
| **Docker Compose**   | -                                  | v2.20.0 or later            |


<br>

### Software Requirements

- **Docker Desktop** (or Docker Engine + Docker Compose): Required for running and managing all containers.
- **Git**: Used for cloning the repository and pulling updates.
- **Visual Studio Code**: Ideal for editing configuration files, environment variables, and scripts. It also offers excellent support through Docker and SQL/PLSQL extensions.
- **Modern Web Browser**: Necessary for accessing APEX and ORDS. Supported browsers include Chrome, Firefox, Edge, and Safari.

<br>

### Network and Port Requirements

- **Internet Connection:** Required to download Docker images during the initial setup.
- **Docker Network:** The default subnet is 192.168.1.0/24 (this is customizable in the docker-compose.yml file).
- **Firewall Permissions:** Docker must be granted permission to create and manage local container networks.
- **Open Host Ports:** Ensure that the following ports are not in use by other services:

<div style="padding: 10px;">
  
| Port | Service | Protocol | Description |
|------|---------|----------|-------------|
| 80   | Reverse Proxy HTTP | HTTP | Redirects to HTTPS |
| 443  | Reverse Proxy HTTPS | HTTPS | Trusted HTTPS (Traefik/Caddy/NPM) |
| 1521 | Oracle Database Listener | TCP | Database connections |
| 3000 | Health Server | HTTPS | Container health checks |
| 5500 | Enterprise Manager Express | HTTPS | Database administration (optional) |
| 8080 | Traefik Dashboard | HTTP | Traefik admin (when using Traefik) |
| 9443 | ORDS/APEX | HTTPS | Direct APEX access (self-signed) |

</div>
  
<br>

> [!NOTE]
> - Oracle Database, SQLcl, and SQL*Plus are pre-installed in the container - no separate installation required.
> - APEX and ORDS are automatically installed on first startup (configurable via `BAW_AUTO_INSTALL_APEX_ON_STARTUP`).

<br>

## Getting Started

<br>

> [!IMPORTANT]
> **⚠️ SECURITY WARNINGS - READ BEFORE FIRST USE**
> 
> **CRITICAL SECURITY STEPS:**
> 1. **Change ALL default passwords** in `.env` file before starting containers
> 2. **Never commit** your `.env` file to version control (already in `.gitignore`)
> 3. **Use strong passwords**: Minimum 12 characters with mixed case, numbers, and symbols
> 4. **Restrict network access**: Bind services to `localhost` only for local development
> 5. **Keep software updated**: Regularly pull the latest Oracle images and update components.
> 
> **Default credentials are publicly visible in `.env.example` - you MUST change them!**

<br>

### 🔐 Security Setup (REQUIRED FIRST STEP)

**Before starting containers, you MUST configure secure credentials.**

#### Option A: Using Secrets Provider (Recommended)

```bash
# Setup with Bitwarden Secrets Manager
./src/scripts/setup/setup-bitwarden.sh

# Or setup with Infisical
./src/scripts/setup/setup-infisical.sh

# Or use manual entry (interactive prompts)
ENV_SECRETS_PROVIDER=manual ./install.sh
```

#### Option B: Manual Configuration

```bash
# 1. Copy the example environment file
cp .env.example .env

# 2. Generate secure passwords
./src/scripts/secrets/generate-safe-password.sh 20

# 3. Edit .env and set ALL passwords
nano .env
```

#### Supported Secrets Providers

| Provider | Type | Setup |
|----------|------|-------|
| **Bitwarden** | Cloud | `setup-bitwarden.sh` |
| **Vaultwarden** | Self-hosted | `setup-bitwarden.sh` with custom URL |
| **Infisical** | Cloud/Self-hosted | `setup-infisical.sh` |
| **Manual** | Interactive | Prompts for each password |
| **Podman Secrets** | Container native | Automatic with Podman |

**Password Requirements:**
- Length: 12-30 characters
- Must contain: uppercase, lowercase, digit, special character
- Forbidden characters: `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- Use `generate-safe-password.sh` to create compliant passwords

**⚠️ Do not skip this step!** Default passwords are publicly known and insecure.

<br>

### 📦 Installation

<br>

### Setup Guide

<br>

#### Step 1: Clone Repository

```bash
git clone https://github.com/baw/oracle-database.git
cd oracle-database
```

<br>

#### Step 2: Environment Configuration

##### Create Environment File

```bash
cp .env.example .env
chmod 600 .env
```

##### Configure Required Variables

Edit `.env` and set the following required parameters:

```bash
# Absolutely Required - Container Won't Start Without These
ENV_DB_PASSWORD=YourSecurePassword123!
ENV_DB_SID=FREE
ENV_DB_SERVICE=FREEPDB1
ENV_DB_CHARACTERSET=AL32UTF8
ENV_NETWORK_SUBNET=192.168.1.0/24
ENV_NETWORK_GATEWAY=192.168.1.1
ENV_IP_DB_SERVER=192.168.1.110
ENV_IP_APP_SERVER=192.168.1.120
ENV_DB_PORT_LISTENER=1521
ENV_SERVER_PORT=3000
ENV_DB_POOL_MIN=1
ENV_DB_POOL_MAX=5
ENV_DB_POOL_INCREMENT=1
ENV_DB_USER=system
ENV_DB_CLIENT=/opt/oracle/instantclient
ENV_DB_CPU_LIMIT=2
ENV_DB_MEMORY_LIMIT=4g
ENV_SERVER_CPU_LIMIT=3.0
ENV_SERVER_MEMORY_LIMIT=3g
ENV_SRC_ORACLE_SQLCL=https://download.oracle.com/otn_software/java/sqldeveloper/sqlcl-latest.zip
ENV_SRC_ORACLE_SQLPLUS=https://download.oracle.com/otn_software/linux/instantclient/2390000/instantclient-sqlplus-linux.arm64-23.9.0.25.07.zip
ENV_SRC_ORACLE_APEX=https://download.oracle.com/otn_software/apex/apex-latest.zip
ENV_SRC_ORACLE_ORDS=https://download.oracle.com/otn_software/java/ords/ords-latest.zip

# Required Only If Using APEX
ENV_APEX_ADMIN_PASSWORD=YourAPEXPassword123
ENV_APEX_ADMIN_USERNAME=ADMIN
ENV_APEX_EMAIL=your-email@example.com
ENV_APEX_DEFAULT_WORKSPACE=INTERNAL
```

> **Security Best Practices:**
> - Use strong passwords with mixed case, numbers, and symbols
> - Never commit `.env` files to version control
> - Restrict file permissions to owner only (`chmod 600`)
> - Rotate passwords regularly in production environments
> - Use different credentials for each environment

<br>

#### Step 3: Run the Installer

The `install.sh` script handles the complete setup process:

```bash
# Standard installation (preserves existing data)
./install.sh

# Fresh installation (removes all data volumes)
./install.sh --clean

# Show help
./install.sh --help
```

**Installer Options:**

| Option | Description |
|--------|-------------|
| `--clean` | Removes existing Oracle data volumes before installation. Use this for a completely fresh install. |
| `--no-cache` | Forces rebuild of container images (enabled by default). |
| `--help` | Shows help message with usage information. |

---

**Magyar / Hungarian:**

Az `install.sh` script kezeli a teljes telepítési folyamatot:

```bash
# Normál telepítés (megőrzi a meglévő adatokat)
./install.sh

# Tiszta telepítés (törli az összes adat volume-ot)
./install.sh --clean

# Súgó megjelenítése
./install.sh --help
```

**Telepítő opciók:**

| Opció | Leírás |
|-------|--------|
| `--clean` | Törli a meglévő Oracle adat volume-okat a telepítés előtt. Használd ezt teljesen friss telepítéshez. |
| `--no-cache` | Kényszeríti a container image-ek újraépítését (alapértelmezetten bekapcsolva). |
| `--help` | Megjeleníti a súgót a használati információkkal. |

---

##### Alternative: Manual Build

If you prefer to build manually:

```bash
docker-compose build --no-cache
```

<br>

#### Step 4: Start Services

##### Option A: Production Mode (Recommended)

Start all services in detached mode:

```bash
docker-compose up -d
```

##### Option B: Development Mode

Start with real-time logs for debugging:

```bash
docker-compose up
```

To stop, press `Ctrl+C` and run:
```bash
docker-compose down
```

##### Option C: Selective Services

Start only specific services:

```bash
# Database only
docker-compose up -d baw-oracle-database

# Management server only
docker-compose up -d baw-oracle-server
```

<br>

#### Step 5: Verify Installation

##### 1. Check Container Status

```bash
docker ps --filter "name=oracle-al-database-26ai" --filter "name=baw-server"
```

**Expected output:**
```
CONTAINER ID   IMAGE                    STATUS                    PORTS
abc123def456   oracle-database:26ai     Up 2 minutes (healthy)    0.0.0.0:1521->1521/tcp
def456ghi789   baw-server:latest     Up 2 minutes (healthy)    0.0.0.0:3000->3000/tcp
```

##### 2. Wait for Database Initialization

Monitor database startup (takes 5-10 minutes on first run):

```bash
docker logs -f oracle-al-database-26ai
```

**Look for:** `DATABASE IS READY TO USE!`

##### 3. Verify Health Endpoints

Test the management server (HTTPS):

```bash
curl -k https://localhost:3000/health
```

**Expected response:**
```json
{
  "status": "healthy",
  "timestamp": "2025-11-25T12:00:00.000Z"
}
```

##### 4. Test Database Connection

Access the management container:

```bash
docker exec -it baw-oracle-server bash
```

Connect to the database:

```bash
sqlcl
```

Expected output: 

```
Connected to:
Oracle AI Database 26ai Free Release 23.26.0.0.0 - Develop, Learn, and Run for Free
Version 23.26.0.0.0
SQL>
```

<br>

### Quick Start

```bash
# 1. Clone and setup
git clone https://github.com/baw/oracle-database.git
cd oracle-database
cp .env.example .env
# Edit .env with your configuration

# 2. Build and start
docker-compose build --no-cache
docker-compose up -d

# 3. Verify
docker ps
docker logs -f oracle-al-database-26ai  # Wait for "READY TO USE"
curl -k https://localhost:3000/health

# 4. (Optional) Run the APEX & ORDS installer inside the database container
docker exec -it oracle-db-container bash
/usr/baw/scripts/apex/install-apex.sh
exit

# APEX / ORDS Web UI: open https://localhost:9443/ords/apex in a browser
# Note: Uses self-signed certificate, accept the browser warning

# 5. Connect
docker exec -it baw-server sqlcl
```

<br>

## Reverse Proxy (Trusted HTTPS)

A reverse proxy is **included by default** and provides **trusted HTTPS certificates** for localhost without installing anything on your host machine.

### Available Proxies

| Proxy | Best For | Admin URL |
|-------|----------|-----------|
| **Traefik** (default) | Enterprise, Docker/K8s, auto-discovery | http://localhost:8080/dashboard/ |
| **Caddy** | Simple localhost development | - |
| **Nginx Proxy Manager** | Visual configuration via Web UI | http://localhost:81 |

### Benefits

- **No browser warnings** - All proxies generate trusted certificates for localhost
- **No host modifications** - Everything runs in containers
- **Automatic certificate management** - Certificates are auto-generated and renewed

### Access URLs (all proxies)

| URL | Description |
|-----|-------------|
| https://localhost/ords/apex | **Primary** - Trusted HTTPS (no browser warnings) |
| https://apex.localhost/ords/apex | Alternative domain |
| https://localhost:9443/ords/apex | Direct access (self-signed cert, bypasses proxy) |

### Configuration

Proxy settings in `.env`:
```bash
ENV_PROXY_TYPE=traefik      # Options: traefik, caddy, npm
ENV_PROXY_HTTP_PORT=80      # HTTP port (redirects to HTTPS)
ENV_PROXY_HTTPS_PORT=443    # HTTPS port (trusted certificate)
ENV_PROXY_ADMIN_PORT=8080   # Admin port (Traefik: 8080, NPM: 81)
```

### Switching Proxies

```bash
# Use Traefik (default)
podman-compose up -d

# Use Caddy
podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d

# Use Nginx Proxy Manager
podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d
```

<br>

# Architecture
The environment consists of two primary containerized services:

<br>

#### Docker Architecture Diagram

```mermaid

---
title: Oracle Sandbox Docker Environment
---
flowchart LR
    subgraph docker[" Docker Environment "]



        direction LR
        
        mgmt["<b>baw-oracle-server</b><br/>(Management Server)<br/><br/>Components:<br/>+ Oracle Linux<br/>+ Oracle Client<br/><br/>Services:<br/>- sqlcl<br/>- sqlplus<br/>- healthcheck<br/><br/>Ports: <br/>- 3000<br/><br/><b>192.168.1.120</b>"]
        
        db["<b>baw-oracle-database</b><br/>(Database Server)<br/><br/>Components:<br/>+ Oracle AI Database 26ai<br/>+ APEX 24.2<br/>+ ORDS 25.4<br/><br/>Ports:<br/>- 1521, 5500<br/><br/><b>192.168.1.110</b>"]
        
         mgmt e1@---> |connects to| db
         e1@{ animation: fast }

    end
    
    style docker fill:#f9f9f9,stroke:#333,stroke-width:3px
    style mgmt fill:#fff,stroke:#333,stroke-width:2px
    style db fill:#fff,stroke:#333,stroke-width:2px


```


    

<br>

#### Database Service (`baw-oracle-database`)

| Component | Details |
|-----------|---------|
| Base Image | Oracle AI Database 26ai Free Edition |
| Container Name | `oracle-al-database-26ai` |
| Database Name | BAW |
| Exposed Ports | • 1521 (Database Listener)<br>• 5500 (Enterprise Manager Express) |
| Network | 192.168.1.10 |
| Resources | • CPU: 1 core<br>• Memory: 3GB |
| Health Check | Every 30s via SQL connectivity test |

<br>

#### Management Server (`baw-oracle-server`)

| Component | Details |
|-----------|---------|
| Base Image | Oracle Linux 9 |
| Container Name | `apex-oracle-server` |
| Exposed Ports | 3000 (Health/HTTPS), 9443 (HTTPS/APEX) |
| Network | 192.168.1.120 |
| Resources | • CPU: 3 cores<br>• Memory: 4GB |
| Integrations | • Oracle SQLcl 25.4<br>• ORDS 25.4 on Tomcat<br>• Oracle Instant Client 23.7<br>• MCP Server |

<br>

## MCP (Model Context Protocol) Integration

The environment includes an MCP server for AI/LLM database access via **stdio** (stdin/stdout through docker exec - no network port required).

### Features
- SQLcl-based MCP server using SQLcl 25.x+ built-in MCP support
- Enables AI assistants (Claude, etc.) to query Oracle databases
- Supports AI-assisted PL/SQL development and database analysis

### Usage

```bash
# Start MCP server manually
docker exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start.sh

# Or use saved connection
docker exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start-mcp-with-saved-connection.sh
```

### Claude Code Configuration

Add to your Claude Code MCP settings:
```json
{
  "mcpServers": {
    "oracle-apex": {
      "command": "docker",
      "args": ["exec", "-i", "apex-oracle-server", "/usr/baw/scripts/oracle/mcp/start.sh"]
    }
  }
}
```

<br>

## Claude Code Integration

This project includes custom skills and agents for Claude Code.

### Available Skills

| Skill | Command | Description |
|-------|---------|-------------|
| Container Management | `/container:dev` | Start, stop, restart, logs, status, rebuild |
| Secrets Setup | `/secrets:setup` | Configure secrets provider |

### Custom Agents

| Agent | Purpose |
|-------|---------|
| `apex-security-auditor` | Security audit for APEX applications and PL/SQL |
| `oracle-plsql-optimizer` | Performance optimization for Oracle/PL/SQL |
| `password-security-agent` | Password escaping and validation |

### Usage Examples

```bash
# In Claude Code
/container:dev start    # Start containers
/container:dev logs     # View logs
/secrets:setup bitwarden # Configure Bitwarden
```


<br>

#### 📋 Version Information

| Component | Version | Release Date | Status |
|-----------|---------|--------------|--------|
| Oracle AI Database | 26ai Free | 2025 | ✅ Production-Ready |
| Oracle APEX | 24.2.0 | October 2024 | ✅ Current Release |
| Oracle ORDS | 25.4 | December 2024 | ✅ Current Release |
| Oracle SQLcl | 25.4 | December 2024 | ✅ Current Release |
| Oracle Instant Client | 23.7 | 2024 | ✅ Stable |
| Oracle Linux | 8 / 9 / 10 | 2024 | ✅ Supported |
| Docker Engine | 24.0.0+ | - | ✅ Required |
| Docker Compose | v2.20.0+ | - | ✅ Required |

<br>

#### 🖥️ Platform Compatibility

| Platform | Architecture | SQL*Plus | SQLcl | APEX | Status |
|----------|-------------|:----------:|:-------:|:------:|--------|
| **Linux (Ubuntu/Debian)** | AMD64 (x86_64) | ✅ | ✅ | ✅ | Fully Supported |
| **Linux (Ubuntu/Debian)** | ARM64 (aarch64) | ⚠️ Fallback | ✅ | ✅ | Supported |
| **macOS (Intel)** | AMD64 (x86_64) | ✅ | ✅ | ✅ | Fully Supported |
| **macOS (Apple Silicon)** | ARM64 (M1/M2/M3) | ⚠️ Fallback | ✅ | ✅ | Supported |
| **Windows (WSL2)** | AMD64 (x86_64) | ✅ | ✅ | ✅ | Supported |

<br>

> [!NOTE]
> SQL*Plus is not natively available on ARM64. SQLcl is automatically used as a fallback.

<br>

## Built-in Tools & Scripts

All scripts are organized in a structured directory layout for better maintainability:

**Container Path Structure:**
```
/usr/baw/scripts/
├── backbone/
│   ├── utils/                    # Shared utilities
│   │   ├── colors.sh             # Color definitions
│   │   ├── logging.sh            # Logging functions
│   │   ├── password-escape.sh    # URL, SQL, XML, shell escaping
│   │   └── generate-safe-password.sh
│   └── build/
│       └── startup.sh            # Container startup
│
├── cli/                          # User-facing CLI tools
│   ├── sqlcl-connect.sh          # SQLcl connection
│   └── sqlplus-connect.sh        # SQL*Plus connection
│
├── oracle/
│   ├── admin/                    # Administrative tools
│   │   ├── healthcheck.sh        # System health monitoring
│   │   └── setup-ssl.sh          # SSL certificate setup
│   ├── apex/                     # APEX management
│   │   ├── install-db.sh         # APEX installation (DB container)
│   │   ├── install-ords.sh       # ORDS installation (server container)
│   │   ├── start.sh              # Start ORDS
│   │   └── stop.sh               # Stop ORDS
│   └── mcp/                      # Model Context Protocol
│       ├── start.sh              # Start MCP server
│       └── setup-saved-connection.sh
│
├── secrets/                      # Secret management
│   ├── provider-interface.sh     # Unified secret loader
│   ├── validate-password.sh      # Password validation
│   ├── generate-safe-password.sh # Safe password generator
│   ├── podman-secrets.sh         # Podman secrets integration
│   └── providers/
│       ├── bitwarden.sh          # Bitwarden provider
│       ├── infisical.sh          # Infisical provider
│       └── manual.sh             # Manual entry provider
│
└── setup/                        # Environment setup
    ├── setup-bitwarden.sh        # Bitwarden configuration
    └── setup-infisical.sh        # Infisical configuration
```

<br>

**Command Aliases:**

| Command | Purpose |
|---------|---------|
| `sqlcl` | Connect to database via SQLcl |
| `sqlplus` | Connect to database via SQL*Plus |
| `healthcheck` | Run comprehensive health check |
| `install-apex` | Install APEX and ORDS |
| `start-apex` / `stop-apex` | Start/Stop ORDS |
| `commands` | List all available commands |

<br>

> [!NOTE]
> All scripts are organized using best practices with a flat structure (max three levels). For detailed documentation, see `src/scripts/README.md`.

<br>

## 📚 Documentation

For comprehensive guides, see the [src/docs](src/docs) directory:

- [Service Management](src/docs/service-management.md) - Container operations, logs, and diagnostics
- [Oracle APEX Installation](src/docs/oracle-apex-installation.md) - APEX setup, ORDS configuration, and endpoints
- [Database Connectivity](src/docs/database-connectivity.md) - Connection methods, parameters, and examples
- [Monitoring & Logs](src/docs/monitoring.md) - Health checks, logging, and resource monitoring
- [Configuration Reference](src/docs/configuration-reference.md) - Environment variables and settings
- [Troubleshooting](src/docs/troubleshooting.md) - Common issues and solutions

<br>

## Change Log / Release History

<br>

| Version | Date       | Type     | Description                                                                                       |
|---------|------------|----------|---------------------------------------------------------------------------------------------------|
| v1.2.0  | 2026-01-08 | Feature  | Multi-provider secrets management, MCP integration, Claude Code skills, Tomcat deployment mode |
| v1.1.0  | 2025-12-15 | Feature  | Two-phase APEX installation, health server, password security utilities |
| v1.0.1  | 2025-12-01 | Fix      | Fix Docker build process with automatic Oracle Client download during build |
| v1.0.0  | 2025-11-30 | Release  | **Foundation Release** - Oracle 26ai Free, APEX 24.2, ORDS 25.4, SQLcl, Docker Compose setup |

<br>

### [v1.2.0] – 2026-01-08

#### Added
- **Secrets Management System**: Multi-provider support (Bitwarden, Vaultwarden, Infisical, Manual, Podman secrets)
- **MCP (Model Context Protocol)**: AI/LLM database access via stdio (docker exec)
- **Claude Code Integration**: Custom skills (`/container:dev`, `/secrets:setup`) and agents
- **Tomcat Deployment Mode**: ORDS.war on Apache Tomcat with HTTPS (port 9443)
- **Password Security**: Safe password generator, context-aware escaping (URL, SQL, XML, Shell)
- **Health Server**: Dedicated health endpoint on port 3000

### [v1.1.0] – 2025-12-15

#### Added
- Two-phase APEX installation (database + server containers)
- Automatic APEX installation on startup
- Comprehensive health check script

### [v1.0.1] – 2025-12-01
- Fix Docker build process with automatic Oracle Client downloads
- Centralize banner display across all scripts
- Fix symlink resolution in scripts

### [v1.0.0] – 2025-11-30

#### Added
- Oracle Database 26ai Free container image
- APEX 24.2, ORDS 25.4, SQLcl integration
- Docker Compose setup (DB + Management Server)
- Core shell scripts (healthcheck, install-apex, SQLcl / SQL*Plus helpers)
- Complete documentation

<br>

## Contributors

| Author | GitHub |
| :-  | :---- |
| **Armand Viktor Bozsik** (Creator & Maintainer) | <a href="https://github.com/bozsikarmand">GitHub</a> |

<br>

### Contributing
We welcome contributions to this project. If you are interested in helping, please open an issue or submit a pull request.

<br>

###### Suggestions & Issues
> If you find any issues or have a great idea in mind, please create an issue on <a href="https://github.com/bozsikarmand/oracle-apex-dev/issues">GitHub</a>.

<br>

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

<br>


> [!IMPORTANT]
> ## Disclaimer
> This project is an independent development and is not affiliated with, endorsed by, or supported by Oracle Corporation. Oracle Corporation owns Oracle Database, Oracle APEX, Oracle ORDS, and related trademarks. Please use Oracle Database Free Edition in accordance with Oracle's license terms.

</br>

<p align="center">
Made with ❤️ for the Oracle development community.
</p>
