**English** · [Magyar](README.hu.md)

# Oracle APEX Developer Environment

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Oracle](https://img.shields.io/badge/Oracle-26ai_Free-F80000?style=flat&logo=oracle&logoColor=white)
![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=flat&logo=docker&logoColor=white)

A containerised development stack with Oracle AI Database 26ai Free, Oracle APEX, ORDS, SQLcl and SQL*Plus. It gives PL/SQL and APEX developers, trainers and learners a reproducible local environment that can be reset quickly.

**Status:** archived (2025–2026). The repository is read-only and no longer maintained.

> [!WARNING]
> **Development and training only.** The environment is not hardened or tuned for production workloads.

## Features

- **Two containers:** an Oracle Database Free container and a management server (Oracle Linux) with SQLcl, SQL*Plus, Oracle Instant Client, ORDS and the APEX installer.
- **APEX and ORDS installed automatically** on first start (can be switched off with `ENV_AUTO_INSTALL_APEX_ON_STARTUP`).
- **ORDS deployment modes:** standalone (embedded Jetty, default) or ORDS on Apache Tomcat with HTTPS (`ENV_ORDS_DEPLOYMENT_MODE`).
- **Database source chosen by the installer:** the Oracle Container Registry image, an image built from Oracle's official Dockerfiles, or the project's own Dockerfile; versions 19c, 21c, 23ai or 26ai.
- **Secrets:** Podman secrets, filled from Bitwarden Secrets Manager (also with a self-hosted Vaultwarden URL), Infisical or manual entry.
- **Password tooling:** a safe password generator, a validator and context-aware escaping (URL, SQL, XML, shell).
- **Custom schemas:** optional CENTRAL, LIB and LIB_LOG schemas with migrations, PL/SQL packages and Java stored procedures (`src/sql/`).
- **Reverse proxy:** Traefik by default; Caddy and Nginx Proxy Manager as alternatives.
- **MCP server:** SQLcl's built-in Model Context Protocol server over stdio (through `docker exec`), so an AI assistant can query the database without a network port.
- **Claude Code integration:** slash commands and agents in `.claude/`.

## Architecture

```mermaid
flowchart LR
    proxy["Reverse proxy<br/>(Traefik, Caddy or NPM)"]
    mgmt["apex-oracle-server<br/>Oracle Linux, ORDS, SQLcl,<br/>SQL*Plus, health server, MCP"]
    db["apex-oracle-database<br/>Oracle AI Database 26ai Free,<br/>APEX"]
    proxy --> mgmt --> db
```

| Compose service | Container | Host ports (loopback only) |
| --- | --- | --- |
| `baw-oracle-database` | `apex-oracle-database` | 1521 (listener), 5500 (EM Express) |
| `baw-oracle-server` | `apex-oracle-server` | 3000 (HTTPS health endpoint), 9443 (HTTPS APEX/ORDS) |
| `traefik` | `apex-traefik-proxy` | 10443 (HTTPS), 10081 (dashboard) |

All three containers share one bridge network. Every host port is bound to the loopback interface and can be changed in `.env`. The Caddy (`docker-compose.caddy.yml`) and Nginx Proxy Manager (`docker-compose.npm.yml`) overlays publish ports 80 and 443 instead.

## Layout

```
install.sh                  interactive installer (database source, version, secrets, build, start)
docker-compose*.yml         base stack and proxy overlays
containers/server/          Dockerfile of the management server
src/scripts/                container scripts: backbone, cli, oracle (admin, apex, mcp), secrets, setup, security
src/sql/                    custom schema migrations, PL/SQL packages, Java sources
build/                      image build script, version and profile configuration (dev, staging, production)
deploy/docker/              Traefik-based production compose files
deploy/helm/oracle-apex/    Helm chart
infrastructure/terraform/   Proxmox VE deployment with OpenTofu/Terraform, cloud-init and provisioners
proxy/                      Traefik, Caddy and Nginx Proxy Manager configuration
docs/en, docs/hu            password requirements, production deployment, Proxmox deployment guide
.claude/                    Claude Code commands, agents and safety rules
```

The container scripts are described in [src/scripts/README.md](src/scripts/README.md).

## Requirements

- Linux, macOS or Windows with WSL2; x86_64 or ARM64 (on ARM64, SQLcl replaces SQL*Plus)
- Podman with podman-compose (the installer uses them), or Docker with Docker Compose
- Git and an internet connection for the first build (Oracle software is downloaded from Oracle's servers)
- Resource limits in the compose file by default: database 2 CPUs and 4 GB RAM, management server 3 CPUs and 4 GB RAM

## Installation

1. Configure credentials first. Either use a secrets provider:

   ```bash
   ./src/scripts/setup/setup-bitwarden.sh     # Bitwarden Secrets Manager or Vaultwarden
   ./src/scripts/setup/setup-infisical.sh     # Infisical
   ENV_SECRETS_PROVIDER=manual ./install.sh   # interactive prompts
   ```

   or create `.env` by hand and change every default password:

   ```bash
   cp .env.example .env
   chmod 600 .env
   ./src/scripts/secrets/generate-safe-password.sh 20
   ```

   Passwords must meet [docs/en/PASSWORD_REQUIREMENTS.md](docs/en/PASSWORD_REQUIREMENTS.md) (12 to 30 characters, upper and lower case, digit and special character).

2. Run the installer:

   ```bash
   ./install.sh            # standard installation, keeps existing data
   ./install.sh --clean    # removes the Oracle data volumes first
   ./install.sh --help     # options (--no-cache is kept for compatibility; builds always skip the cache)
   ```

3. Start, stop or follow the stack:

   ```bash
   podman-compose up -d
   podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d   # with Caddy
   podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d     # with Nginx Proxy Manager
   podman logs -f apex-oracle-database   # first start takes several minutes; wait for "DATABASE IS READY TO USE!"
   ```

4. Check and connect:

   ```bash
   curl -k https://localhost:3000/health
   podman exec -it apex-oracle-server sqlcl
   ```

   APEX is served at `/ords/apex` on port 9443 of `localhost` (self-signed certificate) or through the reverse proxy.

Inside the management container, `commands` lists the aliases, among them `sqlcl`, `sqlplus`, `healthcheck`, `install-apex`, `start-apex` and `stop-apex`.

## Configuration

`.env.example` lists every setting. Important variable names:

- Database: `ENV_DB_IMAGE`, `ENV_DB_SID`, `ENV_DB_SERVICE`, `ENV_DB_CHARACTERSET`, `ENV_DB_PORT_LISTENER`, `ENV_DB_PORT_EM`
- APEX and ORDS: `ENV_INSTALL_APEX`, `ENV_AUTO_INSTALL_APEX_ON_STARTUP`, `ENV_APEX_DEFAULT_WORKSPACE`, `ENV_APEX_ADMIN_USERNAME`, `ENV_ORDS_DEPLOYMENT_MODE`, `ENV_TOMCAT_VERSION`, `ENV_APEX_HTTPS_PORT`
- Software sources: `ENV_SRC_ORACLE_SQLCL`, `ENV_SRC_ORACLE_SQLPLUS`, `ENV_SRC_ORACLE_APEX`, `ENV_SRC_ORACLE_ORDS`, `ENV_SRC_ORACLE_INSTANTCLIENT` (by default the latest SQLcl, APEX and ORDS downloads), plus `ENV_SRC_OFFLINE_*` for offline installs
- Resources: `ENV_DB_CPU_LIMIT`, `ENV_DB_MEMORY_LIMIT`, `ENV_SERVER_CPU_LIMIT`, `ENV_SERVER_MEMORY_LIMIT`
- Proxy and secrets: `ENV_PROXY_TYPE`, `ENV_PROXY_HTTPS_PORT`, `ENV_PROXY_ADMIN_PORT`, `ENV_SECRETS_PROVIDER`

Never commit `.env`; `.gitignore` excludes it.

## MCP server

```bash
podman exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start.sh
podman exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start-mcp-with-saved-connection.sh
```

Claude Code configuration example:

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

## Claude Code integration

| Item | Purpose |
| --- | --- |
| `/container:dev` | start, stop, restart, logs, status, rebuild |
| `/secrets:setup` | configure a secrets provider |
| `apex-security-auditor` agent | security review of APEX applications and PL/SQL |
| `oracle-plsql-optimizer` agent | Oracle and PL/SQL performance |
| `password-security-agent` agent | password escaping and validation |

Read `.claude/SAFETY_RULES.md` before destructive actions.

## Deployment

The stack itself is for development. The repository also contains production-oriented material: Traefik-based compose files in `deploy/docker/` ([docs/en/PRODUCTION_DEPLOYMENT.md](docs/en/PRODUCTION_DEPLOYMENT.md), with Cloudflare Tunnel), a Helm chart in `deploy/helm/oracle-apex/`, and an OpenTofu/Terraform setup for a Proxmox VE VM in `infrastructure/terraform/` ([docs/en/PROXMOX_DEPLOYMENT_GUIDE.md](docs/en/PROXMOX_DEPLOYMENT_GUIDE.md)).

## CI

`.github/workflows/docker-publish.yml` builds a base image of the management server without Oracle components and publishes it to GitHub Container Registry and Docker Hub when a version tag is pushed or when started by hand. Oracle software is not redistributed; it is downloaded at build or install time.

## Tests

The repository has no automated test suite. `healthcheck` inside the management container and the health endpoint on port 3000 check a running stack.

## Documentation

- [docs/README.md](docs/README.md): index of the English and Hungarian guides
- [Password requirements](docs/en/PASSWORD_REQUIREMENTS.md)
- [Production deployment](docs/en/PRODUCTION_DEPLOYMENT.md)
- [Proxmox deployment guide](docs/en/PROXMOX_DEPLOYMENT_GUIDE.md)
- [Container scripts](src/scripts/README.md)
- [Terraform setup](infrastructure/terraform/README_EN.md)

## Licence

MIT, see [LICENSE](LICENSE).

This project is independent and is not affiliated with, endorsed by or supported by Oracle Corporation. Oracle Database, Oracle APEX, ORDS and related names are trademarks of Oracle Corporation. Use Oracle Database Free under Oracle's licence terms.

## Author

Armand Viktor Bozsik ([GitHub](https://github.com/bozsikarmand))
