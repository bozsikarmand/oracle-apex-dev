# Claude Code Configuration - APEX-NEW Project

This directory contains Claude Code customizations for the Oracle APEX Development Environment.

## Quick Start

### Available Slash Commands

#### `/container:dev [action]`
Manage local development container environment.

**Example:**
```
/container:dev start
/container:dev logs
/container:dev status
```

**Actions:** `start`, `stop`, `restart`, `logs`, `status`, `rebuild`, `ssl`

#### `/secrets:setup [provider]`
Configure secret management for the project.

**Example:**
```
/secrets:setup bitwarden
/secrets:setup infisical
/secrets:setup manual
```

**Providers:** `bitwarden`, `vaultwarden`, `infisical`, `infisical-selfhosted`, `manual`

#### `/plsql:analyze [package]`
Analyze PL/SQL code for quality, performance, and security issues.

**Example:**
```
/plsql:analyze lib_authentication_pkg
```

#### `/security:audit [component]`
Perform security audit on the application.

**Example:**
```
/security:audit auth
/security:audit all
```

## Custom Agents

### oracle-plsql-optimizer
Oracle Database and PL/SQL performance optimizer.

**Usage:**
```
Use the oracle-plsql-optimizer agent to analyze slow queries
```

### apex-security-auditor
Oracle APEX security specialist and penetration tester.

**Usage:**
```
Use the apex-security-auditor agent to perform security audit
```

## Safety Hooks

### Protected Operations

#### SQL Destructive Operations
Blocks DROP, TRUNCATE operations - requires manual execution.

#### .env Protection
Blocks all `.env` file modifications.

#### rm -rf Protection
Blocks `rm -rf` commands.

#### Secret Deletion
Blocks `bws secret delete` and `infisical secrets delete`.

#### Podman System Prune
Blocks `podman system prune` - requires manual execution.

### Warning Operations

- File deletion (`rm`, `rmdir`)
- File move/copy (`mv`, `cp`)
- Config file modification
- Podman volume removal

## Allowed Tools

Pre-approved (no confirmation needed):
- `Read`, `Grep`, `Glob`, `Edit`, `Write`
- `Bash(podman:*)`, `Bash(podman-compose:*)`
- `Bash(git:*)`
- `Bash(ls:*)`, `Bash(cat:*)`, `Bash(find:*)`
- `Bash(openssl:*)`, `Bash(chmod:*)`, `Bash(mkdir:*)`
- `Bash(bws:secret:list)`, `Bash(bws:secret:get)`
- `Bash(infisical:secrets)`, `Bash(infisical:run)`

## Project Structure

```
apex-new/
├── .claude/
│   ├── agents/
│   │   ├── oracle-plsql-optimizer.md
│   │   └── apex-security-auditor.md
│   ├── commands/
│   │   ├── container:dev.md
│   │   └── secrets:setup.md
│   ├── settings.json
│   ├── SAFETY_RULES.md
│   └── README.md
├── src/
│   └── scripts/
│       ├── secrets/              # Secret management module
│       │   ├── providers/
│       │   │   ├── manual.sh
│       │   │   ├── bitwarden.sh
│       │   │   └── infisical.sh
│       │   ├── validate-password.sh
│       │   └── select-provider.sh
│       ├── oracle/
│       │   ├── admin/
│       │   │   ├── setup-ssl.sh
│       │   │   └── setup-tomcat.sh
│       │   └── apex/
│       │       └── install.sh
│       └── setup/
│           ├── setup-bitwarden.sh
│           └── setup-infisical.sh
├── Dockerfile
├── docker-compose.yml
└── .env
```

## Secret Management

### Supported Providers

| Provider | Type | Environment Variables |
|----------|------|----------------------|
| Bitwarden Secrets Manager | Cloud | `BWS_ACCESS_TOKEN`, `BWS_PROJECT_ID` |
| Vaultwarden | Self-hosted | `BWS_ACCESS_TOKEN`, `BWS_PROJECT_ID`, `BWS_API_URL` |
| Infisical | Cloud | `INFISICAL_TOKEN`, `INFISICAL_PROJECT_ID` |
| Infisical | Self-hosted | `INFISICAL_TOKEN`, `INFISICAL_PROJECT_ID`, `INFISICAL_API_URL` |
| Manual | Interactive | None (prompts user) |

### Setup Commands

```bash
# Install Bitwarden Secrets Manager CLI
./src/scripts/setup/setup-bitwarden.sh

# Install Infisical CLI
./src/scripts/setup/setup-infisical.sh
```

## ORDS Deployment Modes

| Mode | Description | Configuration |
|------|-------------|---------------|
| `standalone` | ORDS with embedded Jetty (default) | `ENV_ORDS_DEPLOYMENT_MODE=standalone` |
| `tomcat` | ORDS.war in Apache Tomcat | `ENV_ORDS_DEPLOYMENT_MODE=tomcat` |

## Troubleshooting

### "Blocked by hook"
The operation is blocked for security reasons. Run manually.

### Container Won't Start
```bash
podman logs -f apex-oracle-server
./src/scripts/oracle/admin/healthcheck.sh
```

### SSL Error
```bash
setup-ssl
# Accept self-signed certificate in browser
```

### Secret Manager Issues
```bash
# Test Bitwarden connection
bws secret list

# Test Infisical connection
infisical secrets
```

## Customization

### Add New Command
Create a file in `.claude/commands/<name>.md`

### Modify Agent
Edit files in `.claude/agents/` directory

### Modify Hooks
Edit `.claude/settings.json` file

---

**Last Updated**: 2024-12-28
