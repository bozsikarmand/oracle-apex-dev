---
description: Configure secret management provider for Oracle APEX environment
allowed-tools: Read, Write, Edit, Bash(bws:*), Bash(infisical:*), Bash(curl:*), Bash(chmod:*), Bash(mkdir:*)
argument-hint: <provider: bitwarden|vaultwarden|infisical|infisical-selfhosted|manual>
---

# Secret Management Setup

Configure the secret management provider for the Oracle APEX development environment.

## Available Providers

Based on the argument `$ARGUMENTS`, configure one of the following:

### bitwarden
Configure Bitwarden Secrets Manager (cloud):

1. Check if bws CLI is installed:
```bash
which bws || echo "bws CLI not installed"
```

2. If not installed, run the setup script:
```bash
/var/home/abozsik/Projects/apex-new/src/scripts/setup/setup-bitwarden.sh
```

3. Guide user to set environment variables:
```bash
export BWS_ACCESS_TOKEN="<your-access-token>"
export BWS_PROJECT_ID="<your-project-id>"
```

4. Test connection:
```bash
bws secret list
```

5. List required secrets to create in Bitwarden:
   - `oracle_db_password` - Oracle Database SYS password
   - `oracle_apex_admin_password` - APEX Admin password

### vaultwarden
Configure Vaultwarden (self-hosted Bitwarden):

1. Same as bitwarden, plus:
```bash
export BWS_API_URL="https://your-vaultwarden-instance.com"
```

2. Test connection:
```bash
bws --server-url $BWS_API_URL secret list
```

### infisical
Configure Infisical (cloud):

1. Check if Infisical CLI is installed:
```bash
which infisical || echo "Infisical CLI not installed"
```

2. If not installed, run the setup script:
```bash
/var/home/abozsik/Projects/apex-new/src/scripts/setup/setup-infisical.sh
```

3. Guide user to set environment variables:
```bash
export INFISICAL_TOKEN="<your-universal-auth-token>"
export INFISICAL_PROJECT_ID="<your-project-id>"
export INFISICAL_ENVIRONMENT="dev"
```

4. Test connection:
```bash
infisical secrets --projectId=$INFISICAL_PROJECT_ID --env=$INFISICAL_ENVIRONMENT
```

### infisical-selfhosted
Configure self-hosted Infisical:

1. Same as infisical, plus:
```bash
export INFISICAL_API_URL="https://your-infisical-instance.com"
```

2. Login with custom domain:
```bash
infisical login --domain $INFISICAL_API_URL
```

### manual
Configure manual/interactive password entry:

No external setup required. Passwords will be prompted during installation.

Verify the password validation script exists:
```bash
ls -la /var/home/abozsik/Projects/apex-new/src/scripts/secrets/validate-password.sh
```

## Required Secrets

The following secrets must be configured in your secret manager:

| Secret Key | Description | Requirements |
|------------|-------------|--------------|
| `oracle_db_password` | Oracle SYS password | Min 12 chars, upper/lower/number/special |
| `oracle_apex_admin_password` | APEX Admin password | Min 12 chars, upper/lower/number/special |

## Verification

After setup, verify configuration:

```bash
# For Bitwarden/Vaultwarden
bws secret list | grep -E "oracle_db_password|oracle_apex"

# For Infisical
infisical secrets | grep -E "oracle_db_password|oracle_apex"
```

## Usage During Installation

The installation script will automatically use the configured provider:

```bash
# Provider is auto-detected from environment variables
./src/scripts/install-with-secrets.sh

# Or explicitly specify:
SECRETS_PROVIDER=bitwarden ./src/scripts/install-with-secrets.sh
SECRETS_PROVIDER=manual ./src/scripts/install-with-secrets.sh
```

## Environment Variables Reference

### Bitwarden Secrets Manager
| Variable | Description | Required |
|----------|-------------|----------|
| `BWS_ACCESS_TOKEN` | Machine account access token | Yes |
| `BWS_PROJECT_ID` | Project ID containing secrets | Yes |
| `BWS_API_URL` | Vaultwarden URL (self-hosted only) | No |

### Infisical
| Variable | Description | Required |
|----------|-------------|----------|
| `INFISICAL_TOKEN` | Universal Auth token | Yes |
| `INFISICAL_PROJECT_ID` | Project ID | Yes |
| `INFISICAL_ENVIRONMENT` | Environment (dev/staging/prod) | Yes |
| `INFISICAL_API_URL` | Self-hosted URL | No |

## Troubleshooting

### "Authentication failed"
- Verify access token is valid and not expired
- Check project ID is correct
- For self-hosted: verify API URL is accessible

### "Secret not found"
- Ensure secrets are created with exact key names
- Check project/environment is correct
- Verify machine account has read access

### "bws/infisical command not found"
- Run the appropriate setup script
- Ensure PATH includes installation directory
