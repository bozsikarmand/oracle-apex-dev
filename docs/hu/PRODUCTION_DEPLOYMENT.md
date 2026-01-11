# Éles Telepítési Útmutató

**[English version](../en/PRODUCTION_DEPLOYMENT.md)**

Oracle APEX éles telepítés Cloudflare Tunnel + Traefik + Tomcat architektúrával.

## Architektúra

```
Internet → Cloudflare (SSL) → cloudflared → Traefik → ORDS/Tomcat → Oracle DB
```

**Előnyök:**
- Nincs nyitott port a szerveren
- Cloudflare DDoS védelem és WAF
- Zero-trust hozzáférés
- Automatikus SSL tanúsítvány kezelés

## Előfeltételek

- Cloudflare fiók saját domainnel
- Docker/Podman telepítve a szerveren
- Minimum 16GB RAM (8GB DB + 6GB Server + overhead)
- Minimum 4 CPU mag

## 1. Cloudflare Tunnel Létrehozása

### 1.1 A Cloudflare Dashboard-on

1. Belépés: https://one.dash.cloudflare.com
2. Navigálás: **Access → Tunnels**
3. Kattints: **Create a tunnel**
4. Válaszd: **Cloudflared** connector típust
5. Nevezd el: `apex-prod`
6. Másold ki a **Tunnel Token**-t (hosszú base64 string)

### 1.2 Public Hostname Konfiguráció

A tunnel létrehozása után add hozzá a public hostname-t:

1. A tunnel részleteknél kattints: **Public Hostname → Add a public hostname**
2. Konfiguráld:
   - **Subdomain**: `apex` (vagy amit szeretnél)
   - **Domain**: `yourdomain.com` (a te domained)
   - **Service Type**: `HTTPS`
   - **URL**: `traefik:443`
3. **TLS Settings** alatt:
   - Engedélyezd: **No TLS Verify** (Traefik belül self-signed cert-et használ)

## 2. Szerver Előkészítés

### 2.1 Könyvtár Beállítás

```bash
# Klónozd a repót vagy másold a fájlokat
git clone <repo-url> /opt/apex
cd /opt/apex/deploy/docker
```

### 2.2 Environment Fájl

```bash
# Másold a példa fájlt
cp .env.prod.example .env.prod

# Szerkeszd és add hozzá a Cloudflare Tunnel tokent
nano .env.prod
```

Állítsd be legalább ezeket:
```bash
ENV_CLOUDFLARE_TUNNEL_TOKEN=<your_tunnel_token>
ENV_DOMAIN=apex.yourdomain.com
ENV_APEX_EMAIL=admin@yourdomain.com
```

## 3. Secretek Létrehozása

**NE** tárold a jelszavakat a `.env.prod` fájlban! Használj Docker/Podman secret-eket.

### 3.1 Biztonságos Jelszavak Generálása

```bash
# Projekt prefix
PREFIX="apex-prod"

# Biztonságos jelszavak generálása (min. 32 karakter)
openssl rand -base64 32 | podman secret create ${PREFIX}_db_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_admin_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_public_user_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_listener_password -
openssl rand -base64 32 | podman secret create ${PREFIX}_apex_rest_public_user_password -
```

### 3.2 Oracle Database Titkosított Jelszó

A hivatalos Oracle Database image titkosított jelszót vár:

```bash
# Kulcspár generálása
openssl genrsa -out /tmp/oracle_key.pem 2048
openssl rsa -in /tmp/oracle_key.pem -pubout -out /tmp/oracle_key.pub

# Jelszó titkosítása (cseréld le a saját jelszavadra!)
echo -n "$(openssl rand -base64 24)" | \
  openssl pkeyutl -encrypt -pubin -inkey /tmp/oracle_key.pub | \
  base64 -w0 > /tmp/oracle_pwd.enc

# Secretek létrehozása
cat /tmp/oracle_pwd.enc | podman secret create ${PREFIX}_oracle_pwd -
cat /tmp/oracle_key.pem | podman secret create ${PREFIX}_oracle_pwd_privkey -

# Ideiglenes fájlok törlése!
rm -f /tmp/oracle_key.pem /tmp/oracle_key.pub /tmp/oracle_pwd.enc
```

### 3.3 Secretek Ellenőrzése

```bash
podman secret ls | grep apex-prod
```

Várt kimenet:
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

## 4. Telepítés

### 4.1 Image Build és Indítás

```bash
cd /opt/apex/deploy/docker

# Build és indítás
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

### 4.2 Első Indítás - Várakozás

Az első indítás sokáig tart:
- Adatbázis inicializálás: ~5-10 perc
- APEX telepítés: ~10-20 perc
- ORDS konfiguráció: ~5 perc

Kövesd a logokat:
```bash
# Adatbázis
podman logs -f apex-prod-database

# Szerver (ORDS/Tomcat)
podman logs -f apex-prod-server

# Traefik
podman logs -f apex-prod-traefik

# Cloudflare Tunnel
podman logs -f apex-prod-tunnel
```

### 4.3 Státusz Ellenőrzés

```bash
podman ps -a --filter "name=apex-prod"
```

Minden containernek `healthy` státuszban kell lennie.

## 5. Elérés

### 5.1 APEX Elérése

Amikor minden container healthy:

```
https://apex.yourdomain.com/ords/apex
```

### 5.2 Admin Jelszó Lekérése

Ha szeretnéd az automatikusan generált admin jelszót:

```bash
podman exec apex-prod-server cat /run/secrets/apex_admin_password
```

## 6. Monitoring és Karbantartás

### 6.1 Health Check

Beállíthatsz health check-et a Cloudflare dashboard-on:
- URL: `https://apex.yourdomain.com/health`
- Elvárt: HTTP 200

### 6.2 Logok

```bash
# Összes szolgáltatás log
podman-compose -f docker-compose.prod.yml logs -f

# Specifikus szolgáltatás
podman logs -f apex-prod-server
```

### 6.3 Újraindítás

```bash
podman-compose -f docker-compose.prod.yml restart
```

### 6.4 Frissítés

```bash
cd /opt/apex/deploy/docker

# Leállítás
podman-compose -f docker-compose.prod.yml down

# Új verziók letöltése
git pull

# Build és indítás
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d --build
```

## 7. Mentés

### 7.1 Adatbázis Mentés

```bash
# RMAN mentés a containeren belül
podman exec apex-prod-database rman target / <<EOF
BACKUP DATABASE PLUS ARCHIVELOG;
EOF
```

### 7.2 Volume Mentés

```bash
# Szolgáltatások leállítása
podman-compose -f docker-compose.prod.yml down

# Volume-ok mentése
podman volume export apex-prod-oracle-data > backup/oracle-data-$(date +%Y%m%d).tar
podman volume export apex-prod-software > backup/software-$(date +%Y%m%d).tar

# Újraindítás
podman-compose -f docker-compose.prod.yml --env-file .env.prod up -d
```

## 8. Hibaelhárítás

### Cloudflare Tunnel Nem Kapcsolódik

```bash
# Token ellenőrzése
podman logs apex-prod-tunnel

# Ha "failed to connect" hiba:
# - Ellenőrizd az ENV_CLOUDFLARE_TUNNEL_TOKEN értékét
# - Győződj meg róla, hogy a tunnel aktív a Cloudflare dashboard-on
```

### ORDS Nem Indul

```bash
# DB kapcsolat ellenőrzése
podman exec apex-prod-server ping -c 3 oracle-db

# Secretek ellenőrzése
podman exec apex-prod-server ls -la /run/secrets/

# Részletes logok
podman logs apex-prod-server 2>&1 | grep -i error
```

### Adatbázis Nem Healthy

```bash
# Oracle alert log ellenőrzése
podman exec apex-prod-database cat /opt/oracle/diag/rdbms/*/*/trace/alert*.log | tail -100
```

## 9. Biztonsági Ajánlások

1. **Rendszeres Jelszó Rotáció**: Forgasd a secret-eket 90 naponta
2. **Cloudflare Access**: Állíts be extra hitelesítést Cloudflare Access-szel
3. **Tűzfal**: Még nyitott portok nélkül is tartsd aktívan a tűzfalat
4. **Frissítések**: Rendszeresen frissítsd a container image-eket
5. **Mentés**: Automatizáld a napi mentéseket
6. **Monitoring**: Állíts be riasztásokat Cloudflare-ben és a szerveren

## 10. Cloudflare Access (Opcionális)

Extra biztonságért állíts be Cloudflare Access-t:

1. **Access → Applications → Add an application**
2. **Self-hosted** típus
3. Konfiguráld:
   - Application name: `APEX`
   - Session Duration: `24 hours`
   - Application domain: `apex.yourdomain.com`
4. **Add policy**:
   - Policy name: `Allowed Users`
   - Action: `Allow`
   - Include: Email címek vagy Identity provider
