# Safety Rules - APEX-NEW Project

Comprehensive safety rules and guardrails for Oracle APEX development with Claude Code.

---

## Overview

This project implements **strict safety measures** to prevent accidental data loss, security breaches, and production incidents. All rules are enforced via hooks in [settings.json](./settings.json).

---

## Blocked Operations (Require Manual Execution)

### 1. Destructive SQL Operations
**Rule**: DROP and TRUNCATE operations are blocked

```bash
# BLOCKED
sqlplus ... "DROP TABLE lib_users"
sqlplus ... "TRUNCATE TABLE lib_sessions"

# ALLOWED (manually)
sqlplus -s sys/password@localhost:1521/FREEPDB1 as sysdba
SQL> DROP TABLE lib_users;
```

**Reason**: Table deletion is irreversible.

---

### 2. Environment File Modifications
**Rule**: NEVER allow direct `.env` file modifications

```bash
# BLOCKED
claude: "Update .env to add new variable"

# ALLOWED (manually)
nano .env
```

**Reason**: Environment variables contain sensitive credentials.

---

### 3. Destructive File Operations
**Rule**: `rm -rf` commands require manual execution

```bash
# BLOCKED
rm -rf config/ssl/
rm -rf oracle-data/

# ALLOWED (manually)
rm -rf config/ssl/ && setup-ssl
```

**Reason**: Prevents accidental deletion of critical directories.

---

### 4. Podman System Prune
**Rule**: System prune is blocked

```bash
# BLOCKED
podman system prune -a

# ALLOWED (manually)
podman system prune -a --volumes
```

**Reason**: Deletes all unused resources including volumes.

---

### 5. Secret Deletion
**Rule**: Secret deletion in Bitwarden/Infisical is blocked

```bash
# BLOCKED
bws secret delete <SECRET_ID>
infisical secrets delete <SECRET_NAME>

# ALLOWED (manually in terminal)
bws secret delete fc3a93f4-2a16-445b-b0c4-aeaf0102f0ff
```

**Reason**: Secrets are critical infrastructure - deletion must be intentional.

---

## Warning Operations (Proceed with Caution)

### 6. File Deletion
**Rule**: Warning on `rm` or `rmdir` commands

```bash
# WARNING SHOWN
rm old-script.sh

# Message: "File deletion detected. Ensure this is intentional."
```

---

### 7. File Move/Copy
**Rule**: Warning on `mv` or `cp` operations

```bash
# WARNING SHOWN
mv pkgs/old_pkg.sql pkgs/new_pkg.sql

# Message: "File move/copy detected. Verify paths are correct."
```

---

### 8. Podman Volume Removal
**Rule**: Warning before volume deletion

```bash
# WARNING SHOWN
podman volume rm apex_oracle_vol

# Message: "This will delete persistent data."
```

**Reason**: Volume contains Oracle database data.

---

### 9. SQL File Modifications
**Rule**: Check for uncommitted changes

```bash
# WARNING (if uncommitted changes exist)
# Edit pkgs/lib_authentication_pkg.sql

# Message: "Uncommitted changes exist. Consider committing before major modifications."
```

---

### 10. Config File Changes
**Rule**: Warning on config modifications

```bash
# WARNING SHOWN
# Edit config/ords/settings.xml

# Message: "Config file modification. Restart containers if needed."
```

---

## Oracle/PL/SQL Specific Rules

### SQL Operations

**Safe Operations** (Auto-approved):
- `SELECT` queries
- `EXPLAIN PLAN`
- Read operations

**Dangerous Operations** (Blocked):
- `DROP TABLE/INDEX/VIEW`
- `TRUNCATE TABLE`
- `DELETE FROM table` (without WHERE)

### PL/SQL Development

**Always verify**:
- Exception handling in every procedure
- Bind variables usage (SQL injection prevention)
- NOCOPY for large parameters
- Proper logging

---

## Container Specific Rules

### Podman Operations

**Safe**:
```bash
podman ps                    # List
podman logs <container>      # Logs
podman exec <container> ...  # Execute command
```

**Use with caution**:
```bash
podman stop <container>      # Stop
podman rm <container>        # Remove
podman volume rm <volume>    # Volume deletion
```

**Blocked**:
```bash
podman system prune -a       # Deletes everything
```

---

## Secret Management Rules

### Bitwarden Secrets Manager

**Safe**:
```bash
bws secret list              # List secrets
bws secret get <ID>          # Get single secret
bws project list             # List projects
```

**Blocked**:
```bash
bws secret delete <ID>       # Delete secret
```

### Infisical

**Safe**:
```bash
infisical secrets            # List secrets
infisical run -- <command>   # Inject secrets
```

**Blocked**:
```bash
infisical secrets delete     # Delete secret
```

### Password Security

**Requirements** (Oracle rules):
- Minimum 12 characters
- At least 1 uppercase letter (A-Z)
- At least 1 lowercase letter (a-z)
- At least 1 number (0-9)
- At least 1 special character (!@#$%^&*()_+=-)

---

## Pre-Operation Checklists

### Before Database Changes
- [ ] Check git status - clean working directory
- [ ] Create database backup
- [ ] Test in development environment
- [ ] Document changes

### Before Container Operations
- [ ] Check running containers
- [ ] Verify volume status
- [ ] Determine backup importance
- [ ] Have rollback plan

### Before Secret Changes
- [ ] Verify secret manager connection
- [ ] Backup current secrets
- [ ] Test new secrets before replacing
- [ ] Update all dependent services

---

## Rollback Procedures

### Container Rollback
```bash
# Stop
podman-compose down

# Restart fresh
podman-compose up -d
```

### Database Rollback
```sql
-- If you have backup
-- Restore from backup

-- If you ran migration
-- Run rollback script
```

### Secret Rollback
```bash
# Bitwarden - restore from backup
bws secret create <KEY> <OLD_VALUE> <PROJECT_ID>

# Infisical - restore from backup
infisical secrets set <KEY>=<OLD_VALUE>
```

---

## Best Practices Summary

### DO
- **Version control everything** - commit frequently
- **Test locally first** - never test in production
- **Create backups** - before any destructive operation
- **Use secret managers** - never hardcode credentials
- **Rotate secrets** - regularly update passwords

### DON'T
- **Never modify .env directly** - use secret managers
- **Never use rm -rf without backup**
- **Never skip tests**
- **Never commit secrets** - use environment variables
- **Never delete secrets without backup**

---

## Emergency Procedures

### Container Won't Start
```bash
# 1. Check logs
podman logs apex-oracle-server

# 2. Check resources
podman stats

# 3. Restart
podman-compose restart
```

### Database Issue
```bash
# 1. Connect to database
podman exec -it apex-oracle-database sqlplus / as sysdba

# 2. Check status
SQL> SELECT STATUS FROM V$INSTANCE;
```

### Secret Manager Issue
```bash
# 1. Verify authentication
bws secret list  # Should not error

# 2. Check token expiration
echo $BWS_ACCESS_TOKEN  # Verify set

# 3. Re-authenticate if needed
export BWS_ACCESS_TOKEN=<new-token>
```

---

**Remember**: Safety rules exist to protect your work. If a rule blocks you, there's usually a good reason. Take a moment to understand why before bypassing it manually.

**Last Updated**: 2024-12-28
**Maintained By**: Claude Code Safety System
