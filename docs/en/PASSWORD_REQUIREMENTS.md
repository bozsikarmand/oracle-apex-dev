# Password Requirements for Oracle APEX Development Environment

**[Magyar verzió / Hungarian version](../hu/PASSWORD_REQUIREMENTS.md)**

This document describes the password requirements and limitations for all password variables in the Oracle APEX Development Environment.

## Summary Table

| Variable | Max Length | Allowed Characters | Notes |
|----------|------------|-------------------|-------|
| `db_password` | 30 | ALL characters | Oracle SYSTEM user, used by ORDS |
| `apex_admin_password` | 30 | ALL characters | APEX admin login |
| `apex_public_user_password` | 30 | ALL characters | APEX_PUBLIC_USER |
| `apex_listener_password` | 30 | ALL characters | APEX_LISTENER |
| `apex_rest_public_user_password` | 30 | ALL characters | APEX_REST_PUBLIC_USER |
| `dev_password` | 30 | ALL characters | Developer user |
| `workspace_password` | 30 | ALL characters | Custom schema (CENTRAL) |
| `lib_password` | 30 | ALL characters | LIB schema |
| `lib_log_password` | 30 | ALL characters | LIB_LOG schema |

## Password Complexity Requirements

All passwords must meet Oracle's password policy:

- **Minimum length**: 12 characters (recommended)
- **Maximum length**: 30 characters (ORDS limitation)
- **Must contain**:
  - At least 1 uppercase letter (A-Z)
  - At least 1 lowercase letter (a-z)
  - At least 1 digit (0-9)
  - At least 1 special character (any non-alphanumeric)

## Supported Special Characters

This environment supports **ALL printable characters** in passwords!

### Allowed Characters

```
A-Z a-z 0-9
! @ # $ % ^ & * ( ) - _ = + [ ] { } | \ : ; " ' < > , . ? / ~ ` space
```

### NO Forbidden Characters!

Using JSON format (`.secrets.json`) for secrets storage means **every character works**.

## Secrets Storage Format

Secrets are stored in **JSON format** which handles all characters correctly:

```json
{
  "db_password": "MyP@ss'word$123!",
  "apex_admin_password": "Has\"Double'Single<Angle>123",
  "workspace_password": "Any&Character*Works#Here"
}
```

### Why JSON?
- Standard escape sequences handle ALL characters
- No shell interpretation issues
- Works with `jq` and `python3` for reading/writing
- Supported by all programming languages

### Managing Secrets

```bash
# Export secrets to JSON file
./src/scripts/secrets/provider-interface.sh --export /tmp/.secrets.json

# Load secrets from JSON file
./src/scripts/secrets/provider-interface.sh --load-file /tmp/.secrets.json

# Validate current secrets
./src/scripts/secrets/provider-interface.sh --validate
```

## Why 30 Characters Maximum?

While Oracle Database 23ai supports passwords up to 1024 characters, several components have stricter limits:

1. **ORDS (Oracle REST Data Services)**: Has internal limitations around 30 characters for some password fields
2. **loadjava JDBC**: The thin JDBC driver used by loadjava has URL parsing limitations
3. **Legacy compatibility**: Some Oracle tools expect shorter passwords

## Example Valid Passwords

```
SecurePass123#Dev_
MyP@ss$word&123!
Complex<Password>2024
Has'Single"Quotes123
Test^Caret*Star(Parens)123
```

## Password Generation Tips

### Using Bitwarden (Recommended)
Generate passwords with Bitwarden using all available special characters:
- Characters: `!@#$%^&*` (or any others)
- Length: 20-30 characters
- Include uppercase, lowercase, numbers

### Using OpenSSL
```bash
# Generate 24-character password
openssl rand -base64 18 | head -c 24
```

### Manual Generation
Create passwords using:
- Letters: `A-Z`, `a-z`
- Numbers: `0-9`
- Special characters: ANY character you want!

## Bitwarden Secrets Manager

When storing passwords in Bitwarden Secrets Manager, you can use ALL characters including Bitwarden's default special characters: `!@#$%^&*`

### Required Secrets
- `oracle_db_password` - Must be 12-30 chars
- `oracle_apex_admin_password` - Must be 12-30 chars

### Optional Secrets (same requirements)
- `oracle_apex_public_user_password`
- `oracle_apex_listener_password`
- `oracle_apex_rest_public_user_password`
- `oracle_dev_password`
- `oracle_workspace_password`
- `oracle_lib_password`
- `oracle_lib_log_password`

## Troubleshooting

### ORA-01017: invalid username/password
- Verify password length is <= 30 characters
- Check that secrets were loaded correctly from JSON

### ORA-28000: account is locked
- Too many failed login attempts due to password mismatch
- Reset with: `ALTER USER username ACCOUNT UNLOCK;`

### ORDS connection failure
- Check ORDS logs for specific errors
- Verify JSON secrets file is readable

## References

- [Oracle Password Complexity](https://support.oracle.com/knowledge/Oracle%20Database%20Products/2220631_1.html)
- [Oracle 23ai Authentication](https://docs.oracle.com/en/database/oracle/oracle-database/23/dbseg/configuring-authentication.html)
- [JSON Specification](https://www.json.org/)
- [ORDS Configuration](https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/)
