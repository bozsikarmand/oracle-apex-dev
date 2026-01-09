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
| apex-oracle-database | Oracle Database 26ai Free | 1521:1521, 5500:5500 |
| apex-oracle-server | APEX/ORDS Server | 3000 (HTTPS), 9443:9443 (HTTPS) |
| apex-traefik-proxy | Traefik Reverse Proxy (default) | 80, 443, 8080 |

## URLs (Trusted HTTPS)

- APEX: https://localhost/ords/apex (primary, no browser warning)
- APEX Admin: https://localhost/ords/apex_admin
- Alternative: https://apex.localhost/ords/apex
- Direct (self-signed): https://localhost:9443/ords/apex
- Traefik Dashboard: http://localhost:8080/dashboard/
- Health Check: https://localhost:3000/health

## Available Proxies

| Proxy | Command |
|-------|---------|
| Traefik (default) | `podman-compose up -d` |
| Caddy | `podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d` |
| NPM | `podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d` |

## Troubleshooting

If containers fail to start:
1. Check logs: `podman logs apex-oracle-server`
2. Check proxy logs: `podman logs apex-traefik-proxy`
3. Check database status: `podman exec apex-oracle-database /opt/oracle/checkDBStatus.sh`
4. Verify ports are free: `lsof -i :443 -i :9443 -i :1521`

## Notes

- Database takes ~2-3 minutes to start initially
- APEX installation runs on first startup (~5-10 minutes)
- Traefik provides trusted HTTPS certificates - no browser warnings!
