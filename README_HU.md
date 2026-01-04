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
- Oracle Database 26ai Free, előre konfigurálva helyi fejlesztéshez
- APEX 24.2 + ORDS 25.4 teljesen integrálva és használatra készen
- SQLcl & SQL*Plus szkripteléshez, laborokhoz és automatizáláshoz
- Tiszta Docker Compose beállítás (Adatbázis + Menedzsment Szerver)
- Kompatibilis Linux, macOS (Intel/ARM) és Windows WSL2 rendszerekkel
- Egyszerű környezeti változók és port leképezés a könnyű konfigurációhoz
- Beépített szkriptek APEX telepítéshez, állapotellenőrzésekhez és segédprogramokhoz
- Fejlesztőbarát struktúra, ideális képzésekhez, bemutatókhoz és workshopokhoz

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

| Port | Szolgáltatás | Protokoll |
|------|--------------|-----------|
| 3000 | BAW Menedzsment Szerver | HTTP |
| 8080 / 8443 | ORDS és APEX web elérés | HTTP |
| 1521 | Oracle Database Listener | TCP |
| 5500 | Enterprise Manager (opcionális) | HTTP |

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

### 📦 Telepítés

#### 1. lépés: Repository klónozása

```bash
git clone https://github.com/bozsikarmand/oracle-apex-dev.git
cd oracle-apex-dev
```

<br>

#### 2. lépés: Környezet konfigurálása

```bash
cp .env.example .env
chmod 600 .env
```

Szerkeszd a `.env` fájlt és állítsd be a szükséges paramétereket:

```bash
# Feltétlenül szükséges
ENV_DB_PASSWORD=BiztonsagosJelszo123!
ENV_DB_SID=FREE
ENV_DB_SERVICE=FREEPDB1

# APEX használata esetén szükséges
ENV_APEX_ADMIN_PASSWORD=APEXJelszo123
ENV_APEX_ADMIN_USERNAME=ADMIN
ENV_APEX_EMAIL=email@pelda.hu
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

# Egészség végpont tesztelése
curl http://localhost:3000/health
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
curl http://localhost:3000/health

# 4. Csatlakozás
docker exec -it apex-oracle-server sqlcl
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
| Port | 3000 (Állapotellenőrzés) |
| Integrációk | Oracle SQLcl, Oracle APEX, Oracle Instant Client |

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

**Parancs aliasok:**

| Parancs | Cél szkript | Funkció |
|---------|-------------|---------|
| `sqlcl` | `/usr/baw/scripts/cli/sqlcl-connect.sh` | Csatlakozás SQLcl-lel |
| `sqlplus` | `/usr/baw/scripts/cli/sqlplus-connect.sh` | Csatlakozás SQL*Plus-szal |
| `healthcheck` | `/usr/baw/scripts/oracle/admin/healthcheck.sh` | Állapotellenőrzés |
| `install-apex` | `/usr/baw/scripts/oracle/apex/install.sh` | APEX telepítése |
| `uninstall-apex` | `/usr/baw/scripts/oracle/apex/uninstall.sh` | APEX eltávolítása |
| `start-apex` | `/usr/baw/scripts/oracle/apex/start.sh` | ORDS indítása |
| `stop-apex` | `/usr/baw/scripts/oracle/apex/stop.sh` | ORDS leállítása |

<br>

## Változásnapló

| Verzió | Dátum | Típus | Leírás |
|--------|-------|-------|--------|
| v1.0.1 | 2025-12-01 | Javítás | Docker build folyamat javítása automatikus Oracle Client letöltéssel. |
| v1.0.0 | 2025-11-30 | Kiadás | **Alapító kiadás** - Oracle 26ai Free, APEX 24.2, ORDS 25.4, SQLcl, Docker Compose beállítás, alapvető szkriptek és teljes dokumentáció. |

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
