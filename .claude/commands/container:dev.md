---
description: Manage local Oracle APEX development container environment
allowed-tools: Read, Bash(podman:*), Bash(podman-compose:*), Bash(ls:*), Bash(cat:*), Bash(tail:*)
argument-hint: <action: start|stop|restart|logs|status|rebuild|ssl>
---

# Container Development Environment Management

Manage the Oracle APEX local development environment running in Podman containers.

## Available Actions

Based on the argument `$ARGUMENTS`, perform one of the following:

### start
Start the development environment:
```bash
cd /var/home/abozsik/Projects/apex-new
podman-compose up -d
```

Wait for containers to be healthy, then report status.

### stop
Stop the development environment:
```bash
cd /var/home/abozsik/Projects/apex-new
podman-compose down
```

### restart
Restart the development environment:
```bash
cd /var/home/abozsik/Projects/apex-new
podman-compose restart
```

### logs
Show container logs. If a container name is provided after `logs`, show that container's logs:
```bash
# All logs
podman-compose logs --tail=100

# Specific container
podman logs -f apex-oracle-server
podman logs -f apex-oracle-database
```

### status
Show current status of all containers:
```bash
podman ps -a --filter "name=apex-"
podman-compose ps
```

Also check:
- Container health status
- Port mappings
- Resource usage

### rebuild
Rebuild the containers from scratch:
```bash
cd /var/home/abozsik/Projects/apex-new
podman-compose build --no-cache
podman-compose up -d
```

### ssl
Setup or regenerate SSL certificates:
```bash
podman exec apex-oracle-server setup-ssl
podman exec apex-oracle-server start-ords-https
```

Report the HTTPS URL after setup.

## Container Information

| Container | Purpose | Ports |
|-----------|---------|-------|
| apex-oracle-database | Oracle Database 26ai Free | 1522:1521, 5501:5500 |
| apex-oracle-server | APEX/ORDS Server | 3000, 9080:8080, 9443:9443 |

## URLs

- APEX: https://localhost:9443/ords/apex
- APEX Admin: https://localhost:9443/ords/apex_admin
- Health Check: http://localhost:3000/health

## Troubleshooting

If containers fail to start:
1. Check logs: `podman logs apex-oracle-server`
2. Check database status: `podman exec apex-oracle-database /opt/oracle/checkDBStatus.sh`
3. Verify ports are free: `lsof -i :9443 -i :1522`

## Notes

- Database takes ~2-3 minutes to start initially
- APEX installation runs on first startup (~5-10 minutes)
- SSL uses self-signed certificates - accept browser warning
