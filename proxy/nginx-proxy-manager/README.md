# Nginx Proxy Manager Configuration

Nginx Proxy Manager uses a Web UI for configuration instead of config files.

## First-Time Setup

After starting with NPM, access the admin panel:

1. Open: http://localhost:81
2. Login with default credentials:
   - Email: `admin@example.com`
   - Password: `changeme`
3. You'll be prompted to change these on first login

## Configure APEX Proxy Host

1. Go to "Proxy Hosts" → "Add Proxy Host"
2. Configure:
   - **Domain Names**: `localhost`, `apex.localhost`
   - **Scheme**: `https`
   - **Forward Hostname/IP**: `apex-oracle-server`
   - **Forward Port**: `9443`
   - **Block Common Exploits**: ✓
   - **Websockets Support**: ✓

3. SSL Tab:
   - **SSL Certificate**: Request a new SSL Certificate
   - **Force SSL**: ✓
   - **HTTP/2 Support**: ✓

4. Advanced Tab (optional):
   ```nginx
   location / {
       proxy_pass https://apex-oracle-server:9443;
       proxy_ssl_verify off;
       proxy_set_header Host $host;
       proxy_set_header X-Real-IP $remote_addr;
       proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
       proxy_set_header X-Forwarded-Proto $scheme;
   }
   ```

## Access URLs

After configuration:
- APEX: https://localhost/ords/apex
- NPM Admin: http://localhost:81

## Data Persistence

NPM data is stored in Docker volumes:
- `npm_data` - NPM configuration and certificates
- `npm_mysql` - NPM database (MariaDB)

## Notes

- NPM requires more resources than Caddy/Traefik (~100MB+ RAM)
- Web UI makes it easy for users unfamiliar with config files
- Not recommended for Kubernetes (no native support)
