# 🚀 Oracle Sandbox – Fejlesztői Környezet

<div align="center">

[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Oracle](https://img.shields.io/badge/Oracle-26ai_Free-F80000?style=flat&logo=oracle&logoColor=white)
[![Database](https://img.shields.io/badge/Oracle%20AI%20DB-26ai-blue.svg)](https://www.oracle.com/database/free/)
![Docker](https://img.shields.io/badge/docker-%230db7ed.svg?style=flat&logo=docker&logoColor=white)
[![APEX](https://img.shields.io/badge/APEX-24.2-red.svg)](https://apex.oracle.com)
[![ORDS](https://img.shields.io/badge/ORDS-25.4-success.svg)](https://www.oracle.com/database/technologies/appdev/rest.html)
[![SQLcl](https://img.shields.io/badge/SQLcl-25.4-blueviolet.svg)](https://www.oracle.com/database/sqldeveloper/technologies/sqlcl/)

**[English](README.md)** | **Magyar**

</div>

<br>

# Áttekintés

Az **Oracle AI Database 26ai Free - Fejlesztői Környezet** egy tiszta, teljesen konténerizált fejlesztői stack-et kínál, amely modern alkalmazásfejlesztésre, mélyreható technikai tanulásra és az Oracle legújabb AI-képességeinek gyakorlati felfedezésére lett tervezve. Az **Oracle Database 26ai Free**, **APEX 24.2**, **ORDS 25.4** és **SQLcl** kombinálásával egy egységes Docker-alapú környezetben ez a beállítás egyszerűsíti a telepítést, és konzisztens, reprodukálható munkaterületet biztosít macOS, Linux és Windows WSL2 környezetekben.

Ez a környezet kifejezetten **PL/SQL fejlesztők**, **APEX építők**, **adatbázis adminisztrátorok (DBA-k)**, **architektúrák**, **oktatók** és a szélesebb **Oracle közösség** számára készült. Megbízható és hordozható alapot nyújt gyors prototípus-készítéshez, REST API fejlesztéshez, workshopokhoz és tantermi képzésekhez.

<br>

> [!WARNING]
> **CSAK FEJLESZTÉSI ÉS OKTATÁSI KÖRNYEZET**
>
> Ez a környezet kizárólag **fejlesztési**, **tesztelési**, **kiértékelési** és **oktatási** célokra készült. Nem biztonságos, nem megerősített és nem optimalizált éles üzemi terhelésekre.

<br>

# 📑 Tartalomjegyzék
- [Áttekintés](#áttekintés)
- [Főbb jellemzők](#főbb-jellemzők)
- [Felhasználási területek](#felhasználási-területek)
- [Előfeltételek](#előfeltételek)
- [Első lépések](#első-lépések)
- [Architektúra](#architektúra)
- [Beépített eszközök és szkriptek](#beépített-eszközök-és-szkriptek)
- [Változásnapló](#változásnapló)
- [Közreműködők](#közreműködők)
- [Licenc](#licenc)

<br>

## Főbb jellemzők

### Alapplatform
- Oracle Database 26ai Free, előre konfigurálva helyi fejlesztéshez
- APEX 24.2 + ORDS 25.4 teljesen integrálva és használatra készen
- SQLcl & SQL*Plus szkripteléshez, laborokhoz és automatizáláshoz
- Tiszta Docker Compose beállítás (Adatbázis + Menedzsment Szerver)
- Kompatibilis Linux, macOS (Intel/ARM) és Windows WSL2 rendszerekkel

### Biztonság és titkosítás-kezelés
- **Többszolgáltatós titkosítás-kezelés**: Bitwarden, Vaultwarden, Infisical vagy manuális bevitel
- **Podman secrets integráció** biztonságos hitelesítő adatok tárolásához
- **Biztonságos jelszó generátor** konfigurálható szabályokkal
- **Kontextus-függő jelszó escape-elés** (URL, SQL, XML, Shell, JDBC)

### AI és automatizálás
- **MCP (Model Context Protocol) szerver** AI/LLM adatbázis-hozzáféréshez (stdio-alapú, docker exec-en keresztül)
- **Claude Code integráció** egyéni skill-ekkel és ágensekkel
- Előre elkészített ágensek biztonsági audithoz és PL/SQL optimalizáláshoz

### Telepítési opciók
- **Standalone ORDS** beépített Jetty szerverrel
- **Tomcat telepítési mód** HTTPS-sel a 9443-as porton
- Kétfázisú APEX telepítés (adatbázis + szerver konténerek)
- Automatikus állapotfigyelés a 3000-es porton

<br>

## Felhasználási területek

| Felhasználási terület | Leírás |
|----------------------|--------|
| **Izolált fejlesztési és tesztelési környezet** | Reprodukálható, konténerizált Oracle példányok, amelyek lehetővé teszik a fejlesztők számára a változtatások tesztelését és a tiszta projektkörnyezetek fenntartását. |
| **Technológiai felfedezés** | Biztonságos, izolált sandbox az Oracle AI Database legújabb funkcióinak és fejlesztési munkafolyamatainak felfedezéséhez. |
| **Proof of Concept (POC)** | Rugalmas, ideiglenes környezet prototípusok készítéséhez és technikai megközelítések validálásához. |
| **APEX alkalmazásfejlesztés** | Mindent egyben tartalmazó, low-code fejlesztési platform APEX 24.2, ORDS 25.4 és adatbázis szolgáltatásokkal. |
| **Közösség és együttműködés** | Megosztott munkaterület teszteléshez, közös projektekhez és hackathonokhoz az Oracle ökoszisztémán belül. |
| **Szakmai képzés és oktatás** | Átfogó, gyakorlati tanulási platform Oracle Database, SQL, PL/SQL, APEX és ORDS fókusszal. |

<br>

## Előfeltételek

### 🖥️ Rendszerkövetelmények

| Erőforrás | Minimum | Ajánlott |
|-----------|---------|----------|
| **Operációs rendszer** | - | Linux, macOS vagy Windows WSL2-vel |
| **CPU** | 2 mag (x86_64 vagy ARM64) | 2+ mag (x86_64 vagy ARM64) |
| **RAM** | 4 GB | **8 GB vagy több** |
| **Lemezterület** | 12 GB szabad | 20+ GB szabad lemezterület |
| **Swap terület** | - | 2 GB (vagy a RAM kétszerese) |
| **Docker Engine** | - | 24.0.0 vagy újabb |
| **Docker Compose** | - | v2.20.0 vagy újabb |

<br>

### Szoftverkövetelmények

- **Docker Desktop** (vagy Docker Engine + Docker Compose): Szükséges az összes konténer futtatásához.
- **Git**: A repository klónozásához és frissítések letöltéséhez.
- **Visual Studio Code**: Ideális konfigurációs fájlok és szkriptek szerkesztéséhez.
- **Modern webböngésző**: Az APEX és ORDS eléréséhez (Chrome, Firefox, Edge, Safari).

<br>

### Hálózati és portkövetelmények

| Port | Szolgáltatás | Protokoll | Leírás |
|------|--------------|-----------|--------|
| 80   | Reverse Proxy HTTP | HTTP | Átirányítás HTTPS-re |
| 443  | Reverse Proxy HTTPS | HTTPS | Megbízható HTTPS (Traefik/Caddy/NPM) |
| 1521 | Oracle Database Listener | TCP | Adatbázis kapcsolatok |
| 3000 | Health Server | HTTPS | Konténer állapotellenőrzés |
| 5500 | Enterprise Manager Express | HTTPS | Adatbázis adminisztráció (opcionális) |
| 8080 | Traefik Dashboard | HTTP | Traefik admin (Traefik használatakor) |
| 9443 | ORDS/APEX | HTTPS | Közvetlen APEX hozzáférés (önaláírt) |

<br>

## Első lépések

> [!IMPORTANT]
> **⚠️ BIZTONSÁGI FIGYELMEZTETÉS**
>
> **KRITIKUS BIZTONSÁGI LÉPÉSEK:**
> 1. **Változtass meg MINDEN alapértelmezett jelszót** a `.env` fájlban a konténerek indítása előtt
> 2. **Soha ne commitold** a `.env` fájlt verziókezelőbe
> 3. **Használj erős jelszavakat**: Minimum 12 karakter vegyes karakterekkel
> 4. **Korlátozd a hálózati hozzáférést**: Kösd a szolgáltatásokat csak `localhost`-hoz

<br>

### 🔐 Biztonsági beállítás (KÖTELEZŐ ELSŐ LÉPÉS)

#### A opció: Titkosítás-szolgáltató használata (Ajánlott)

```bash
# Beállítás Bitwarden Secrets Manager-rel
./src/scripts/setup/setup-bitwarden.sh

# Vagy Infisical-lal
./src/scripts/setup/setup-infisical.sh

# Vagy manuális bevitel (interaktív)
ENV_SECRETS_PROVIDER=manual ./install.sh
```

#### B opció: Manuális konfiguráció

```bash
# 1. Példa környezeti fájl másolása
cp .env.example .env

# 2. Biztonságos jelszavak generálása
./src/scripts/secrets/generate-safe-password.sh 20

# 3. .env szerkesztése
nano .env
```

#### Támogatott titkosítás-szolgáltatók

| Szolgáltató | Típus | Beállítás |
|-------------|-------|-----------|
| **Bitwarden** | Felhő | `setup-bitwarden.sh` |
| **Vaultwarden** | Saját szerver | `setup-bitwarden.sh` egyéni URL-lel |
| **Infisical** | Felhő/Saját | `setup-infisical.sh` |
| **Manual** | Interaktív | Jelszavak bekérése egyenként |
| **Podman Secrets** | Konténer natív | Automatikus Podman-nel |

**Jelszó követelmények:**
- Hossz: 12-30 karakter
- Tartalmaznia kell: nagybetű, kisbetű, szám, speciális karakter
- Tiltott karakterek: `! # @ $ % ^ & * ( ) [ ] { } | \ ; : ' " < > , . ? /`
- Használd a `generate-safe-password.sh` scriptet megfelelő jelszavak generálásához

<br>

### 📦 Telepítés

#### 1. lépés: Repository klónozása

```bash
git clone https://github.com/bozsikarmand/oracle-apex-dev.git
cd oracle-apex-dev
```

<br>

#### 3. lépés: Telepítő futtatása

Az `install.sh` szkript kezeli a teljes telepítési folyamatot:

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

<br>

#### 4. lépés: Szolgáltatások indítása

```bash
# Éles mód (ajánlott)
docker-compose up -d

# Fejlesztői mód (valós idejű naplók)
docker-compose up
```

<br>

#### 5. lépés: Telepítés ellenőrzése

```bash
# Konténer állapot ellenőrzése
docker ps

# Adatbázis naplók figyelése (várj a "DATABASE IS READY TO USE!" üzenetre)
docker logs -f apex-oracle-database

# Egészség végpont tesztelése (HTTPS)
curl -k https://localhost:3000/health
```

<br>

### Gyors indítás

```bash
# 1. Klónozás és beállítás
git clone https://github.com/bozsikarmand/oracle-apex-dev.git
cd oracle-apex-dev
cp .env.example .env
# Szerkeszd a .env fájlt

# 2. Telepítés
./install.sh

# 3. Ellenőrzés
docker ps
curl -k https://localhost:3000/health

# 4. Csatlakozás
docker exec -it apex-oracle-server sqlcl
```

<br>

## Reverse Proxy (Megbízható HTTPS)

A reverse proxy **alapértelmezetten be van építve** és **megbízható HTTPS tanúsítványokat** biztosít localhost-hoz anélkül, hogy bármit telepítenél a gazdagépedre.

### Elérhető proxy-k

| Proxy | Legjobb | Admin URL |
|-------|---------|-----------|
| **Traefik** (alapértelmezett) | Enterprise, Docker/K8s, auto-discovery | http://localhost:8080/dashboard/ |
| **Caddy** | Egyszerű localhost fejlesztés | - |
| **Nginx Proxy Manager** | Vizuális konfiguráció Web UI-n | http://localhost:81 |

### Előnyök

- **Nincs böngésző figyelmeztetés** - Minden proxy megbízható tanúsítványokat generál localhost-hoz
- **Nincs gazdagép módosítás** - Minden konténerekben fut
- **Automatikus tanúsítványkezelés** - A tanúsítványok automatikusan generálódnak és megújulnak

### Hozzáférési URL-ek (minden proxy)

| URL | Leírás |
|-----|--------|
| https://localhost/ords/apex | **Elsődleges** - Megbízható HTTPS (nincs böngésző figyelmeztetés) |
| https://apex.localhost/ords/apex | Alternatív domain |
| https://localhost:9443/ords/apex | Közvetlen hozzáférés (önaláírt, proxy megkerülésével) |

### Konfiguráció

Proxy beállítások a `.env`-ben:
```bash
ENV_PROXY_TYPE=traefik      # Opciók: traefik, caddy, npm
ENV_PROXY_HTTP_PORT=80      # HTTP port (átirányít HTTPS-re)
ENV_PROXY_HTTPS_PORT=443    # HTTPS port (megbízható tanúsítvány)
ENV_PROXY_ADMIN_PORT=8080   # Admin port (Traefik: 8080, NPM: 81)
```

### Proxy váltás

```bash
# Traefik használata (alapértelmezett)
podman-compose up -d

# Caddy használata
podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d

# Nginx Proxy Manager használata
podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d
```

<br>

# Architektúra

A környezet két fő konténerizált szolgáltatásból áll:

#### Adatbázis szolgáltatás (`baw-oracle-database`)

| Komponens | Részletek |
|-----------|-----------|
| Alap image | Oracle AI Database 26ai Free Edition |
| Konténer név | `apex-oracle-database` |
| Portok | 1521 (Listener), 5500 (Enterprise Manager) |
| Erőforrások | CPU: 2 mag, Memória: 4GB |

<br>

#### Menedzsment szerver (`baw-oracle-server`)

| Komponens | Részletek |
|-----------|-----------|
| Alap image | Oracle Linux 9 |
| Konténer név | `apex-oracle-server` |
| Portok | 3000 (Health/HTTPS), 9443 (HTTPS/APEX) |
| Hálózat | 192.168.1.120 |
| Erőforrások | CPU: 3 mag, Memória: 4GB |
| Integrációk | Oracle SQLcl 25.4, ORDS 25.4 Tomcat-en, Oracle Instant Client 23.7, MCP szerver |

<br>

## MCP (Model Context Protocol) Integráció

A környezet tartalmaz egy MCP szervert AI/LLM adatbázis-hozzáféréshez **stdio**-n keresztül (stdin/stdout docker exec-en át - nincs szükség hálózati portra).

### Funkciók
- SQLcl-alapú MCP szerver a SQLcl 25.x+ beépített MCP támogatásával
- AI asszisztensek (Claude, stb.) számára Oracle adatbázis lekérdezés
- AI-támogatott PL/SQL fejlesztés és adatbázis elemzés

### Használat

```bash
# MCP szerver manuális indítása
docker exec -it apex-oracle-server /usr/baw/scripts/oracle/mcp/start.sh
```

### Claude Code Konfiguráció

Add hozzá a Claude Code MCP beállításokhoz:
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

## Claude Code Integráció

A projekt tartalmaz egyéni skill-eket és ágenseket Claude Code-hoz.

### Elérhető Skill-ek

| Skill | Parancs | Leírás |
|-------|---------|--------|
| Konténer kezelés | `/container:dev` | Indítás, leállítás, újraindítás, naplók, státusz |
| Titkosítás beállítás | `/secrets:setup` | Titkosítás-szolgáltató konfigurálása |

### Egyéni Ágensek

| Ágens | Cél |
|-------|-----|
| `apex-security-auditor` | Biztonsági audit APEX alkalmazásokhoz és PL/SQL-hez |
| `oracle-plsql-optimizer` | Teljesítmény optimalizálás Oracle/PL/SQL-hez |
| `password-security-agent` | Jelszó escape-elés és validálás |

<br>

#### 📋 Verzió információk

| Komponens | Verzió | Státusz |
|-----------|--------|---------|
| Oracle AI Database | 26ai Free | ✅ Éles-kész |
| Oracle APEX | 24.2.0 | ✅ Aktuális kiadás |
| Oracle ORDS | 25.4 | ✅ Aktuális kiadás |
| Oracle SQLcl | 25.4 | ✅ Aktuális kiadás |
| Docker Engine | 24.0.0+ | ✅ Szükséges |
| Docker Compose | v2.20.0+ | ✅ Szükséges |

<br>

#### 🖥️ Platform kompatibilitás

| Platform | Architektúra | SQL*Plus | SQLcl | APEX | Státusz |
|----------|--------------|:--------:|:-----:|:----:|---------|
| **Linux (Ubuntu/Debian)** | AMD64 | ✅ | ✅ | ✅ | Teljesen támogatott |
| **Linux (Ubuntu/Debian)** | ARM64 | ⚠️ Fallback | ✅ | ✅ | Támogatott |
| **macOS (Intel)** | AMD64 | ✅ | ✅ | ✅ | Teljesen támogatott |
| **macOS (Apple Silicon)** | ARM64 | ⚠️ Fallback | ✅ | ✅ | Támogatott |
| **Windows (WSL2)** | AMD64 | ✅ | ✅ | ✅ | Támogatott |

> [!NOTE]
> SQL*Plus nem érhető el natívan ARM64-en. Az SQLcl automatikusan fallback-ként használatos.

<br>

## Beépített eszközök és szkriptek

**Konténer útvonal struktúra:**
```
/usr/baw/scripts/
├── backbone/
│   ├── utils/                    # Megosztott segédprogramok
│   │   ├── colors.sh             # Szín definíciók
│   │   ├── logging.sh            # Naplózási funkciók
│   │   ├── password-escape.sh    # URL, SQL, XML, shell escape-elés
│   │   └── generate-safe-password.sh
│   └── build/
│       └── startup.sh            # Konténer indítás
│
├── cli/                          # CLI eszközök
│   ├── sqlcl-connect.sh          # SQLcl kapcsolat
│   └── sqlplus-connect.sh        # SQL*Plus kapcsolat
│
├── oracle/
│   ├── admin/                    # Adminisztrációs eszközök
│   │   ├── healthcheck.sh        # Állapotellenőrzés
│   │   └── setup-ssl.sh          # SSL tanúsítvány beállítás
│   ├── apex/                     # APEX kezelés
│   │   ├── install-db.sh         # APEX telepítés (DB konténer)
│   │   ├── install-ords.sh       # ORDS telepítés (szerver konténer)
│   │   ├── start.sh              # ORDS indítás
│   │   └── stop.sh               # ORDS leállítás
│   └── mcp/                      # Model Context Protocol
│       ├── start.sh              # MCP szerver indítás
│       └── setup-saved-connection.sh
│
├── secrets/                      # Titkosítás-kezelés
│   ├── provider-interface.sh     # Egységes titkosítás betöltő
│   ├── validate-password.sh      # Jelszó validálás
│   ├── generate-safe-password.sh # Biztonságos jelszó generátor
│   └── providers/
│       ├── bitwarden.sh          # Bitwarden szolgáltató
│       ├── infisical.sh          # Infisical szolgáltató
│       └── manual.sh             # Manuális bevitel
│
└── setup/                        # Környezet beállítás
    ├── setup-bitwarden.sh        # Bitwarden konfiguráció
    └── setup-infisical.sh        # Infisical konfiguráció
```

**Parancs aliasok:**

| Parancs | Funkció |
|---------|---------|
| `sqlcl` | Csatlakozás adatbázishoz SQLcl-lel |
| `sqlplus` | Csatlakozás adatbázishoz SQL*Plus-szal |
| `healthcheck` | Átfogó állapotellenőrzés futtatása |
| `install-apex` | APEX és ORDS telepítése |
| `start-apex` / `stop-apex` | ORDS indítás/leállítás |
| `commands` | Elérhető parancsok listázása |

<br>

## Változásnapló

| Verzió | Dátum | Típus | Leírás |
|--------|-------|-------|--------|
| v1.2.0 | 2026-01-08 | Funkció | Többszolgáltatós titkosítás-kezelés, MCP integráció, Claude Code skill-ek, Tomcat telepítési mód |
| v1.1.0 | 2025-12-15 | Funkció | Kétfázisú APEX telepítés, health szerver, jelszó biztonsági eszközök |
| v1.0.1 | 2025-12-01 | Javítás | Docker build folyamat javítása automatikus Oracle Client letöltéssel |
| v1.0.0 | 2025-11-30 | Kiadás | **Alapító kiadás** - Oracle 26ai Free, APEX 24.2, ORDS 25.4, SQLcl, Docker Compose |

<br>

### [v1.2.0] – 2026-01-08

#### Hozzáadva
- **Titkosítás-kezelő rendszer**: Többszolgáltatós támogatás (Bitwarden, Vaultwarden, Infisical, Manuális, Podman secrets)
- **MCP (Model Context Protocol)**: AI/LLM adatbázis-hozzáférés stdio-n keresztül (docker exec)
- **Claude Code Integráció**: Egyéni skill-ek (`/container:dev`, `/secrets:setup`) és ágensek
- **Tomcat telepítési mód**: ORDS.war Apache Tomcat-en HTTPS-sel (9443-as port)
- **Jelszó biztonság**: Biztonságos jelszó generátor, kontextus-függő escape-elés (URL, SQL, XML, Shell)
- **Health szerver**: Dedikált állapot végpont a 3000-es porton

### [v1.1.0] – 2025-12-15

#### Hozzáadva
- Kétfázisú APEX telepítés (adatbázis + szerver konténerek)
- Automatikus APEX telepítés indításkor
- Átfogó állapotellenőrző szkript

### [v1.0.1] – 2025-12-01
- Docker build folyamat javítása automatikus Oracle Client letöltéssel
- Banner megjelenítés központosítása
- Symlink feloldás javítása szkriptekben

### [v1.0.0] – 2025-11-30

#### Hozzáadva
- Oracle Database 26ai Free konténer image
- APEX 24.2, ORDS 25.4, SQLcl integráció
- Docker Compose beállítás (DB + Menedzsment Szerver)
- Alapvető shell szkriptek és teljes dokumentáció

<br>

## Közreműködők

| Szerző | GitHub |
| :- | :---- |
| **Bozsik Armand Viktor** (Készítő és karbantartó) | <a href="https://github.com/bozsikarmand">GitHub</a> |

<br>

### Közreműködés
Szívesen fogadunk közreműködéseket ehhez a projekthez. Ha szeretnél segíteni, nyiss egy issue-t vagy küldj pull request-et.

<br>

###### Javaslatok és problémák
> Ha hibát találsz vagy van egy jó ötleted, kérlek hozz létre egy issue-t a <a href="https://github.com/bozsikarmand/oracle-apex-dev/issues">GitHub</a>-on.

<br>

## Licenc

Ez a projekt MIT licenc alatt áll - lásd a [LICENSE](LICENSE) fájlt a részletekért.

<br>

> [!IMPORTANT]
> ## Jogi nyilatkozat
> Ez a projekt független fejlesztés, és nem kapcsolódik az Oracle Corporation-höz, nem támogatott és nem jóváhagyott általa. Az Oracle Database, Oracle APEX, Oracle ORDS és kapcsolódó védjegyek az Oracle Corporation tulajdonát képezik. Kérjük, használd az Oracle Database Free Edition-t az Oracle licencfeltételeinek megfelelően.

</br>

<p align="center">
Készült ❤️-tel az Oracle fejlesztői közösségnek.
</p>
