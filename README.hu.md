[English](README.md) · **Magyar**

# Oracle APEX fejlesztői környezet

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Oracle](https://img.shields.io/badge/Oracle-26ai_Free-F80000?style=flat&logo=oracle&logoColor=white)
![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=flat&logo=docker&logoColor=white)

Konténeres fejlesztői környezet Oracle AI Database 26ai Free, Oracle APEX, ORDS, SQLcl és SQL*Plus komponensekkel. PL/SQL- és APEX-fejlesztőknek, oktatóknak és tanulóknak ad reprodukálható, gyorsan visszaállítható helyi környezetet.

**Állapot:** archivált (2025–2026). A repository csak olvasható, nincs tovább karbantartva.

> [!WARNING]
> **Csak fejlesztésre és oktatásra.** A környezet nincs megerősítve (hardening) és éles terhelésre hangolva.

## Funkciók

- **Két konténer:** egy Oracle Database Free konténer és egy menedzsmentszerver (Oracle Linux) SQLcl-lel, SQL*Plusszal, Oracle Instant Clienttel, ORDS-szel és az APEX-telepítővel.
- **Az APEX és az ORDS automatikusan települ** az első induláskor (az `ENV_AUTO_INSTALL_APEX_ON_STARTUP` változóval kikapcsolható).
- **ORDS-futtatási módok:** önálló (beágyazott Jetty, alapértelmezett) vagy ORDS Apache Tomcaten HTTPS-sel (`ENV_ORDS_DEPLOYMENT_MODE`).
- **Az adatbázis forrását a telepítő kérdezi meg:** az Oracle Container Registry image-e, az Oracle hivatalos Dockerfile-jaiból épített image vagy a projekt saját Dockerfile-ja; 19c, 21c, 23ai vagy 26ai verzió.
- **Titkok:** Podman secrets, amelyeket Bitwarden Secrets Manager (saját üzemeltetésű Vaultwarden URL-lel is), Infisical vagy kézi bevitel tölt fel.
- **Jelszóeszközök:** biztonságos jelszógenerátor, ellenőrző és környezetfüggő escape-elés (URL, SQL, XML, shell).
- **Egyedi sémák:** opcionális CENTRAL, LIB és LIB_LOG séma migrációkkal, PL/SQL csomagokkal és Java tárolt eljárásokkal (`src/sql/`).
- **Reverse proxy:** alapértelmezetten Traefik; alternatívaként Caddy és Nginx Proxy Manager.
- **MCP-szerver:** az SQLcl beépített Model Context Protocol szervere stdio-n keresztül (`docker exec`-kel), így egy MI-asszisztens hálózati port nélkül kérdezheti le az adatbázist.
- **Claude Code integráció:** slash parancsok és agentek a `.claude/` könyvtárban.

## Architektúra

```mermaid
flowchart LR
    proxy["Reverse proxy<br/>(Traefik, Caddy vagy NPM)"]
    mgmt["apex-oracle-server<br/>Oracle Linux, ORDS, SQLcl,<br/>SQL*Plus, health szerver, MCP"]
    db["apex-oracle-database<br/>Oracle AI Database 26ai Free,<br/>APEX"]
    proxy --> mgmt --> db
```

| Compose szolgáltatás | Konténer | Hostportok (csak loopback) |
| --- | --- | --- |
| `baw-oracle-database` | `apex-oracle-database` | 1521 (listener), 5500 (EM Express) |
| `baw-oracle-server` | `apex-oracle-server` | 3000 (HTTPS health végpont), 9443 (HTTPS APEX/ORDS) |
| `traefik` | `apex-traefik-proxy` | 10443 (HTTPS), 10081 (dashboard) |

A három konténer egy közös bridge hálózaton van. Minden hostport a loopback interfészre köt, és az `.env`-ben módosítható. A Caddy (`docker-compose.caddy.yml`) és az Nginx Proxy Manager (`docker-compose.npm.yml`) kiegészítő fájl ehelyett a 80-as és a 443-as portot publikálja.

## Felépítés

```
install.sh                  interaktív telepítő (adatbázisforrás, verzió, titkok, build, indítás)
docker-compose*.yml         alap stack és proxy-kiegészítések
containers/server/          a menedzsmentszerver Dockerfile-ja
src/scripts/                konténerszkriptek: backbone, cli, oracle (admin, apex, mcp), secrets, setup, security
src/sql/                    egyedi sémák migrációi, PL/SQL csomagok, Java források
build/                      image-buildszkript, verzió- és profilkonfiguráció (dev, staging, production)
deploy/docker/              Traefik-alapú éles compose fájlok
deploy/helm/oracle-apex/    Helm chart
infrastructure/terraform/   Proxmox VE telepítés OpenTofuval/Terraformmal, cloud-inittel és provisionerekkel
proxy/                      Traefik-, Caddy- és Nginx Proxy Manager-konfiguráció
docs/en, docs/hu            jelszókövetelmények, éles telepítés, Proxmox telepítési útmutató
.claude/                    Claude Code parancsok, agentek és biztonsági szabályok
```

A konténerszkripteket a [src/scripts/README_HU.md](src/scripts/README_HU.md) írja le.

## Követelmények

- Linux, macOS vagy Windows WSL2-vel; x86_64 vagy ARM64 (ARM64-en az SQL*Plus helyett SQLcl fut)
- Podman podman-compose-zal (a telepítő ezeket használja), vagy Docker Docker Compose-zal
- Git és internetkapcsolat az első buildhez (az Oracle-szoftvereket az Oracle szervereiről tölti le)
- A compose fájl alapértelmezett erőforráskorlátai: adatbázis 2 CPU és 4 GB RAM, menedzsmentszerver 3 CPU és 4 GB RAM

## Telepítés

1. Először a hitelesítő adatokat állítsd be. Vagy titokkezelő szolgáltatással:

   ```bash
   ./src/scripts/setup/setup-bitwarden.sh     # Bitwarden Secrets Manager vagy Vaultwarden
   ./src/scripts/setup/setup-infisical.sh     # Infisical
   ENV_SECRETS_PROVIDER=manual ./install.sh   # interaktív bevitel
   ```

   vagy hozd létre kézzel az `.env` fájlt, és cserélj le benne minden alapértelmezett jelszót:

   ```bash
   cp .env.example .env
   chmod 600 .env
   ./src/scripts/secrets/generate-safe-password.sh 20
   ```

   A jelszavaknak meg kell felelniük a [docs/hu/PASSWORD_REQUIREMENTS.md](docs/hu/PASSWORD_REQUIREMENTS.md) előírásainak (12–30 karakter, kis- és nagybetű, számjegy és speciális karakter).

2. Futtasd a telepítőt:

   ```bash
   ./install.sh            # normál telepítés, a meglévő adatok megmaradnak
   ./install.sh --clean    # előbb törli az Oracle adatvolume-okat
   ./install.sh --help     # opciók (a --no-cache csak kompatibilitás miatt maradt; a build mindig cache nélkül fut)
   ```

3. Indítás, leállítás, naplók követése:

   ```bash
   podman-compose up -d
   podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d   # Caddyvel
   podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d     # Nginx Proxy Managerrel
   podman logs -f apex-oracle-database   # az első indulás néhány percig tart; várd meg a "DATABASE IS READY TO USE!" sort
   ```

4. Ellenőrzés és csatlakozás:

   ```bash
   curl -k https://localhost:3000/health
   podman exec -it apex-oracle-server sqlcl
   ```

   Az APEX a `localhost` 9443-as portján, a `/ords/apex` útvonalon érhető el (önaláírt tanúsítvánnyal), vagy a reverse proxyn keresztül.

A menedzsmentkonténerben a `commands` parancs listázza az aliasokat, köztük: `sqlcl`, `sqlplus`, `healthcheck`, `install-apex`, `start-apex` és `stop-apex`.

## Konfiguráció

Minden beállítás az `.env.example`-ben szerepel. A fontosabb változónevek:

- Adatbázis: `ENV_DB_IMAGE`, `ENV_DB_SID`, `ENV_DB_SERVICE`, `ENV_DB_CHARACTERSET`, `ENV_DB_PORT_LISTENER`, `ENV_DB_PORT_EM`
- APEX és ORDS: `ENV_INSTALL_APEX`, `ENV_AUTO_INSTALL_APEX_ON_STARTUP`, `ENV_APEX_DEFAULT_WORKSPACE`, `ENV_APEX_ADMIN_USERNAME`, `ENV_ORDS_DEPLOYMENT_MODE`, `ENV_TOMCAT_VERSION`, `ENV_APEX_HTTPS_PORT`
- Szoftverforrások: `ENV_SRC_ORACLE_SQLCL`, `ENV_SRC_ORACLE_SQLPLUS`, `ENV_SRC_ORACLE_APEX`, `ENV_SRC_ORACLE_ORDS`, `ENV_SRC_ORACLE_INSTANTCLIENT` (alapértelmezetten az SQLcl, az APEX és az ORDS legfrissebb letöltése), valamint az `ENV_SRC_OFFLINE_*` változók offline telepítéshez
- Erőforrások: `ENV_DB_CPU_LIMIT`, `ENV_DB_MEMORY_LIMIT`, `ENV_SERVER_CPU_LIMIT`, `ENV_SERVER_MEMORY_LIMIT`
- Proxy és titkok: `ENV_PROXY_TYPE`, `ENV_PROXY_HTTPS_PORT`, `ENV_PROXY_ADMIN_PORT`, `ENV_SECRETS_PROVIDER`

Az `.env` fájlt soha ne commitold; a `.gitignore` kizárja.

## MCP-szerver

```bash
podman exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start.sh
podman exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start-mcp-with-saved-connection.sh
```

Példa Claude Code konfigurációra:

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

## Claude Code integráció

| Elem | Cél |
| --- | --- |
| `/container:dev` | indítás, leállítás, újraindítás, naplók, állapot, újraépítés |
| `/secrets:setup` | titokkezelő szolgáltatás beállítása |
| `apex-security-auditor` agent | APEX-alkalmazások és PL/SQL biztonsági átvizsgálása |
| `oracle-plsql-optimizer` agent | Oracle- és PL/SQL-teljesítmény |
| `password-security-agent` agent | jelszavak escape-elése és ellenőrzése |

Romboló műveletek előtt olvasd el a `.claude/SAFETY_RULES.md` fájlt.

## Telepítés éles környezetbe

Maga a stack fejlesztésre készült. A repository éles célú anyagot is tartalmaz: Traefik-alapú compose fájlokat a `deploy/docker/` alatt ([docs/hu/PRODUCTION_DEPLOYMENT.md](docs/hu/PRODUCTION_DEPLOYMENT.md), Cloudflare Tunnellel), Helm chartot a `deploy/helm/oracle-apex/` alatt, valamint OpenTofu/Terraform-konfigurációt egy Proxmox VE VM-hez az `infrastructure/terraform/` alatt ([docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md](docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md)).

## CI

A `.github/workflows/docker-publish.yml` a menedzsmentszerver Oracle-komponensek nélküli alap-image-ét buildeli, és verziótag pusholásakor vagy kézi indításra a GitHub Container Registryben és a Docker Hubon publikálja. Az Oracle-szoftvereket a projekt nem terjeszti tovább; ezek build vagy telepítés közben töltődnek le.

## Tesztek

A repositoryban nincs automatizált tesztcsomag. Futó stacket a menedzsmentkonténer `healthcheck` parancsa és a 3000-es porton lévő health végpont ellenőriz.

## Dokumentáció

- [docs/README.md](docs/README.md): az angol és magyar útmutatók jegyzéke
- [Jelszókövetelmények](docs/hu/PASSWORD_REQUIREMENTS.md)
- [Éles telepítés](docs/hu/PRODUCTION_DEPLOYMENT.md)
- [Proxmox telepítési útmutató](docs/hu/PROXMOX_DEPLOYMENT_GUIDE.md)
- [Konténerszkriptek](src/scripts/README_HU.md)
- [Terraform-konfiguráció](infrastructure/terraform/README.md)

## Licenc

MIT, lásd [LICENSE](LICENSE).

A projekt független, nem áll kapcsolatban az Oracle Corporationnel, és az Oracle nem támogatja vagy hagyja jóvá. Az Oracle Database, az Oracle APEX, az ORDS és a kapcsolódó nevek az Oracle Corporation védjegyei. Az Oracle Database Free az Oracle licencfeltételei szerint használható.

## Szerző

Bozsik Armand Viktor ([GitHub](https://github.com/bozsikarmand))
