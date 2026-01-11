# Jelszó Követelmények az Oracle APEX Fejlesztői Környezethez

**[English version](../en/PASSWORD_REQUIREMENTS.md)**

Ez a dokumentum ismerteti a jelszó követelményeket és korlátozásokat az Oracle APEX Fejlesztői Környezet összes jelszó változójára.

## Összefoglaló Táblázat

| Változó | Max. Hossz | Engedélyezett Karakterek | Megjegyzés |
|---------|------------|--------------------------|------------|
| `db_password` | 30 | MINDEN karakter | Oracle SYSTEM user, ORDS használja |
| `apex_admin_password` | 30 | MINDEN karakter | APEX admin belépés |
| `apex_public_user_password` | 30 | MINDEN karakter | APEX_PUBLIC_USER |
| `apex_listener_password` | 30 | MINDEN karakter | APEX_LISTENER |
| `apex_rest_public_user_password` | 30 | MINDEN karakter | APEX_REST_PUBLIC_USER |
| `dev_password` | 30 | MINDEN karakter | Fejlesztői felhasználó |
| `workspace_password` | 30 | MINDEN karakter | Egyéni séma (CENTRAL) |
| `lib_password` | 30 | MINDEN karakter | LIB séma |
| `lib_log_password` | 30 | MINDEN karakter | LIB_LOG séma |

## Jelszó Komplexitási Követelmények

Minden jelszónak meg kell felelnie az Oracle jelszó szabályzatának:

- **Minimális hossz**: 12 karakter (ajánlott)
- **Maximális hossz**: 30 karakter (ORDS korlátozás)
- **Tartalmaznia kell**:
  - Legalább 1 nagybetűt (A-Z)
  - Legalább 1 kisbetűt (a-z)
  - Legalább 1 számjegyet (0-9)
  - Legalább 1 speciális karaktert (bármilyen nem alfanumerikus)

## Támogatott Speciális Karakterek

Ez a környezet **MINDEN nyomtatható karaktert** támogat a jelszavakban!

### Engedélyezett Karakterek

```
A-Z a-z 0-9
! @ # $ % ^ & * ( ) - _ = + [ ] { } | \ : ; " ' < > , . ? / ~ ` szóköz
```

### NINCSENEK Tiltott Karakterek!

A JSON formátum (`.secrets.json`) használata a secretek tárolására azt jelenti, hogy **minden karakter működik**.

## Secretek Tárolási Formátuma

A secretek **JSON formátumban** vannak tárolva, ami helyesen kezeli az összes karaktert:

```json
{
  "db_password": "MyP@ss'word$123!",
  "apex_admin_password": "Has\"Double'Single<Angle>123",
  "workspace_password": "Any&Character*Works#Here"
}
```

### Miért JSON?

- Standard escape szekvenciák kezelik az ÖSSZES karaktert
- Nincs shell értelmezési probléma
- Működik `jq` és `python3` eszközökkel olvasás/írás
- Minden programozási nyelv támogatja

### Secretek Kezelése

```bash
# Secretek exportálása JSON fájlba
./src/scripts/secrets/provider-interface.sh --export /tmp/.secrets.json

# Secretek betöltése JSON fájlból
./src/scripts/secrets/provider-interface.sh --load-file /tmp/.secrets.json

# Jelenlegi secretek validálása
./src/scripts/secrets/provider-interface.sh --validate
```

## Miért Maximum 30 Karakter?

Bár az Oracle Database 23ai támogatja az 1024 karakteres jelszavakat, több komponensnek szigorúbb korlátai vannak:

1. **ORDS (Oracle REST Data Services)**: Belső korlátozásai vannak bizonyos jelszó mezőknél körülbelül 30 karakterig
2. **loadjava JDBC**: A thin JDBC driver URL elemzési korlátozásai vannak
3. **Legacy kompatibilitás**: Egyes Oracle eszközök rövidebb jelszavakat várnak

## Példa Érvényes Jelszavak

```
SecurePass123#Dev_
MyP@ss$word&123!
Complex<Password>2024
Has'Single"Quotes123
Test^Caret*Star(Parens)123
```

## Jelszó Generálási Tippek

### Bitwarden Használata (Ajánlott)
Generálj jelszavakat Bitwardennel minden elérhető speciális karakterrel:
- Karakterek: `!@#$%^&*` (vagy bármi más)
- Hossz: 20-30 karakter
- Tartalmaz nagybetűt, kisbetűt, számokat

### OpenSSL Használata
```bash
# 24 karakteres jelszó generálása
openssl rand -base64 18 | head -c 24
```

### Manuális Generálás
Hozz létre jelszavakat az alábbiak használatával:
- Betűk: `A-Z`, `a-z`
- Számok: `0-9`
- Speciális karakterek: BÁRMILYEN karakter amit szeretnél!

## Bitwarden Secrets Manager

Amikor jelszavakat tárolsz a Bitwarden Secrets Managerben, használhatod az ÖSSZES karaktert, beleértve a Bitwarden alapértelmezett speciális karaktereit: `!@#$%^&*`

### Kötelező Secretek
- `oracle_db_password` - 12-30 karakter kell legyen
- `oracle_apex_admin_password` - 12-30 karakter kell legyen

### Opcionális Secretek (ugyanazok a követelmények)
- `oracle_apex_public_user_password`
- `oracle_apex_listener_password`
- `oracle_apex_rest_public_user_password`
- `oracle_dev_password`
- `oracle_workspace_password`
- `oracle_lib_password`
- `oracle_lib_log_password`

## Hibaelhárítás

### ORA-01017: invalid username/password
- Ellenőrizd, hogy a jelszó hossza <= 30 karakter
- Ellenőrizd, hogy a secretek helyesen lettek betöltve a JSON-ból

### ORA-28000: account is locked
- Túl sok sikertelen bejelentkezési kísérlet jelszó eltérés miatt
- Visszaállítás: `ALTER USER username ACCOUNT UNLOCK;`

### ORDS kapcsolati hiba
- Ellenőrizd az ORDS logokat a specifikus hibákért
- Ellenőrizd, hogy a JSON secrets fájl olvasható-e

## Hivatkozások

- [Oracle Password Complexity](https://support.oracle.com/knowledge/Oracle%20Database%20Products/2220631_1.html)
- [Oracle 23ai Authentication](https://docs.oracle.com/en/database/oracle/oracle-database/23/dbseg/configuring-authentication.html)
- [JSON Specification](https://www.json.org/)
- [ORDS Configuration](https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/)
