# Production Deployment Guide

**[Magyar verzió / Hungarian version](../hu/PRODUCTION_DEPLOYMENT.md)**

Oracle APEX production deployment with Cloudflare Tunnel + Traefik + Tomcat architecture.

## Architecture

```
Internet → Cloudflare (SSL) → cloudflared → Traefik → ORDS/Tomcat → Oracle DB
```

**Benefits:**
- No open ports on the server
- Cloudflare DDoS protection and WAF
- Zero-trust access
- Automatic SSL certificate management

## Prerequisites

- Cloudflare account with your own domain
- Docker/Podman installed on the server
- Minimum 16GB RAM (8GB DB + 6GB Server + overhead)
- Minimum 4 CPU cores

## 1. Creating Cloudflare Tunnel

### 1.1 On Cloudflare Dashboard

1. Log in: https://one.dash.cloudflare.com
2. Navigate: **Access → Tunnels**
3. Click: **Create a tunnel**
4. Select: **Cloudflared** connector type
5. Name it: `apex-prod`
6. Copy the **Tunnel Token** (long base64 string)

### 1.2 Public Hostname Configuration

After creating the tunnel, add the public hostname:

1. In tunnel details click: **Public Hostname → Add a public hostname**
2. Configure:
   - **Subdomain**: `apex` (or your preference)
   - **Domain**: `yourdomain.com` (your domain)
   - **Service Type**: `HTTPS`
   - **URL**: `traefik:443`
3. Under **TLS Settings**:
   - Enable: **No TLS Verify** (Traefik uses self-signed cert internally)

## 2. Server Preparation

### 2.1 Directory Setup

```bash
# Clone the repo or copy the files
git clone <repo-url> /opt/apex
cd /opt/apex/deploy/docker
```

### 2.2 Environment File

```bash
# Copy the example file
cp .env.prod.example .env.prod

# Edit and add the Cloudflare Tunnel token
nano .env.prod
```

Set at least these:
```bash
ENV_CLOUDFLARE_TUNNEL_TOKEN=<your_tunnel_token>
ENV_DOMAIN=apex.yourdomain.com
ENV_APEX_EMAIL=admin@yourdomain.com
```

## 3. Creating Secrets

**DO NOT** store passwords in the `.env.prod` file! Use Docker/Podman secrets.

### 3.1 Generating Secure Passwords

```bash
# Project prefix
PREFIX="apex-prod"

# Generate secure passwords (min. 32 characters)
openssl rand -base64 32 | podman secret create ${PREFIX}_db_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_admin_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_public_user_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_listener_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_rest_public_user_password -
```

### 3.2 Oracle Database Encrypted Password

The official Oracle Database image expects an encrypted password:

```bash
# Generate key pair
openssl genrsa -out /tmp/oracle_key.pem 2048
openssl rsa -in /tmp/oracle_key.pem -pubout -out /tmp/oracle_key.pub

# Encrypt password (replace with your own password!)
echo -n "$(openssl rand -base64 24)" | \
  openssl pkeyutl -encrypt -pubin -inkey /tmp/oracle_key.pub | \
  base64 -w0 > /tmp/oracle_pwd.enc

# Create secrets
cat /tmp/oracle_pwd.enc | podman secret create ${PREFIX}_oracle_pwd -
cat /tmp/oracle_key.pem | podman secret create ${PREFIX}_oracle_pwd_privkey -

# Delete temp files!
rm -f /tmp/oracle_key.pem /tmp/oracle_key.pub /tmp/oracle_pwd.enc
```

### 3.3 Verify Secrets

```bash
podman secret ls | grep apex-prod
```

Expected output:
```
ID           NAME
xxx          apex-prod_db_password
xxx          apex-prod_apex_admin_password
xxx          apex-prod_apex_public_user_password
xxx          apex-prod_apex_listener_password
xxx          apex-prod_apex_rest_public_user_password
xxx          apex-prod_oracle_pwd
xxx          apex-prod_oracle_pwd_privkey
```

## 4. Deployment

### 4.1 Image Build and Start

```bash
cd /opt/apex/deploy/docker

# Build and start
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

### 4.2 First Start - Waiting

The first start takes a long time:
- Database initialization: ~5-10 minutes
- APEX installation: ~10-20 minutes
- ORDS configuration: ~5 minutes

Follow the logs:
```bash
# Database
podman logs -f apex-prod-database

# Server (ORDS/Tomcat)
podman logs -f apex-prod-server

# Traefik
podman logs -f apex-prod-traefik

# Cloudflare Tunnel
podman logs -f apex-prod-tunnel
```

### 4.3 Status Check

```bash
podman ps -a --filter "name=apex-prod"
```

All containers should be in `healthy` state.

## 5. Access

### 5.1 Accessing APEX

Once all containers are healthy:

```
https://apex.yourdomain.com/ords/apex
```

### 5.2 Getting Admin Password

If you want the auto-generated admin password:

```bash
podman exec apex-prod-server cat /run/secrets/apex_admin_password
```

## 6. Monitoring and Maintenance

### 6.1 Health Check

You can set up health checks in the Cloudflare dashboard:
- URL: `https://apex.yourdomain.com/health`
- Expected: HTTP 200

### 6.2 Logs

```bash
# All service logs
podman-compose -f docker-compose.prod.yml logs -f

# Specific service
podman logs -f apex-prod-server
```

### 6.3 Restart

```bash
podman-compose -f docker-compose.prod.yml restart
```

### 6.4 Update

```bash
cd /opt/apex/deploy/docker

# Stop
podman-compose -f docker-compose.prod.yml down

# Pull new versions
git pull

# Build and start
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

## 7. Backup

### 7.1 Database Backup

```bash
# RMAN backup inside the container
podman exec apex-prod-database rman target / <<EOF
BACKUP DATABASE PLUS ARCHIVELOG;
EOF
```

### 7.2 Volume Backup

```bash
# Stop services
podman-compose -f docker-compose.prod.yml down

# Backup volumes
podman volume export apex-prod-oracle-data > backup/oracle-data-$(date +%Y%m%d).tar
podman volume export apex-prod-software > backup/software-$(date +%Y%m%d).tar

# Restart
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d
```

## 8. Troubleshooting

### Cloudflare Tunnel Not Connecting

```bash
# Check the token
podman logs apex-prod-tunnel

# If "failed to connect" error:
# - Verify the ENV_CLOUDFLARE_TUNNEL_TOKEN value
# - Make sure the tunnel is active on Cloudflare dashboard
```

### ORDS Not Starting

```bash
# Check DB connection
podman exec apex-prod-server ping -c 3 oracle-db

# Check secrets
podman exec apex-prod-server ls -la /run/secrets/

# View detailed logs
podman logs apex-prod-server 2>&1 | grep -i error
```

### Database Not Healthy

```bash
# Check Oracle alert log
podman exec apex-prod-database cat /opt/oracle/diag/rdbms/*/*/trace/alert*.log | tail -100
```

## 9. Security Recommendations

1. **Regular Password Rotation**: Rotate secrets every 90 days
2. **Cloudflare Access**: Set up extra authentication with Cloudflare Access
3. **Firewall**: Even without open ports, keep the firewall active
4. **Updates**: Regularly update container images
5. **Backup**: Automate daily backups
6. **Monitoring**: Set up alerts in Cloudflare and on the server

## 10. Cloudflare Access (Optional)

For extra security, set up Cloudflare Access:

1. **Access → Applications → Add an application**
2. **Self-hosted** type
3. Configure:
   - Application name: `APEX`
   - Session Duration: `24 hours`
   - Application domain: `apex.yourdomain.com`
4. **Add policy**:
   - Policy name: `Allowed Users`
   - Action: `Allow`
   - Include: Email addresses or Identity provider
