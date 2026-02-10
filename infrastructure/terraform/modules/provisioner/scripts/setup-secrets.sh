#!/bin/bash
################################################################################
# Setup secrets from secret manager for Oracle APEX deployment
# Supports: Bitwarden, Infisical
################################################################################

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Configuration from environment
SECRETS_PROVIDER="${SECRETS_PROVIDER:-bitwarden}"
SECRET_PREFIX="apex-prod"

################################################################################
# Install Bitwarden Secrets CLI
################################################################################
install_bws() {
    if command -v bws &> /dev/null; then
        log_success "BWS CLI already installed: $(bws --version)"
        return 0
    fi

    log_info "Installing Bitwarden Secrets CLI..."

    # Download and install bws
    local BWS_VERSION="0.5.0"
    local ARCH=$(uname -m)

    case "$ARCH" in
        x86_64) ARCH="x86_64" ;;
        aarch64) ARCH="aarch64" ;;
        *) log_error "Unsupported architecture: $ARCH"; exit 1 ;;
    esac

    curl -sLo /tmp/bws.zip \
        "https://github.com/bitwarden/sdk/releases/download/bws-v${BWS_VERSION}/bws-${ARCH}-unknown-linux-gnu-${BWS_VERSION}.zip"

    unzip -o /tmp/bws.zip -d /tmp/
    sudo mv /tmp/bws /usr/local/bin/bws
    sudo chmod +x /usr/local/bin/bws
    rm -f /tmp/bws.zip

    log_success "BWS CLI installed: $(bws --version)"
}

################################################################################
# Install Infisical CLI
################################################################################
install_infisical() {
    if command -v infisical &> /dev/null; then
        log_success "Infisical CLI already installed: $(infisical --version)"
        return 0
    fi

    log_info "Installing Infisical CLI..."

    # Install via official script
    curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.rpm.sh' | sudo -E bash
    sudo dnf install -y infisical

    log_success "Infisical CLI installed: $(infisical --version)"
}

################################################################################
# Load secrets from Bitwarden
################################################################################
load_bitwarden_secrets() {
    log_info "Loading secrets from Bitwarden..."

    if [ -z "${BWS_ACCESS_TOKEN:-}" ] || [ -z "${BWS_PROJECT_ID:-}" ]; then
        log_error "BWS_ACCESS_TOKEN and BWS_PROJECT_ID must be set"
        exit 1
    fi

    # Build bws command
    local BWS_CMD="bws --access-token $BWS_ACCESS_TOKEN"
    if [ -n "${BWS_API_URL:-}" ]; then
        BWS_CMD="$BWS_CMD --server-url $BWS_API_URL"
    fi

    # Test connection
    log_info "Testing Bitwarden connection..."
    $BWS_CMD secret list > /dev/null || {
        log_error "Failed to connect to Bitwarden"
        exit 1
    }

    # Fetch secrets
    local SECRETS_JSON
    SECRETS_JSON=$($BWS_CMD secret list 2>/dev/null)

    # Extract required secrets
    export BAW_DB_PASSWORD=$(echo "$SECRETS_JSON" | jq -r '.[] | select(.key == "oracle_db_password") | .value')
    export BAW_APEX_ADMIN_PASSWORD=$(echo "$SECRETS_JSON" | jq -r '.[] | select(.key == "oracle_apex_admin_password") | .value')

    # Extract optional secrets with fallbacks
    local APEX_PUBLIC=$(echo "$SECRETS_JSON" | jq -r '.[] | select(.key == "oracle_apex_public_user_password") | .value // empty')
    local APEX_LISTENER=$(echo "$SECRETS_JSON" | jq -r '.[] | select(.key == "oracle_apex_listener_password") | .value // empty')
    local APEX_REST=$(echo "$SECRETS_JSON" | jq -r '.[] | select(.key == "oracle_apex_rest_public_user_password") | .value // empty')

    export BAW_APEX_PUBLIC_USER_PASSWORD="${APEX_PUBLIC:-$BAW_APEX_ADMIN_PASSWORD}"
    export BAW_APEX_LISTENER_PASSWORD="${APEX_LISTENER:-$BAW_APEX_ADMIN_PASSWORD}"
    export BAW_APEX_REST_PUBLIC_USER_PASSWORD="${APEX_REST:-$BAW_APEX_ADMIN_PASSWORD}"

    # Validate required secrets
    if [ -z "$BAW_DB_PASSWORD" ] || [ "$BAW_DB_PASSWORD" == "null" ]; then
        log_error "Missing required secret: oracle_db_password"
        exit 1
    fi

    if [ -z "$BAW_APEX_ADMIN_PASSWORD" ] || [ "$BAW_APEX_ADMIN_PASSWORD" == "null" ]; then
        log_error "Missing required secret: oracle_apex_admin_password"
        exit 1
    fi

    log_success "Secrets loaded from Bitwarden"
}

################################################################################
# Load secrets from Infisical
################################################################################
load_infisical_secrets() {
    log_info "Loading secrets from Infisical..."

    if [ -z "${INFISICAL_TOKEN:-}" ] || [ -z "${INFISICAL_PROJECT_ID:-}" ]; then
        log_error "INFISICAL_TOKEN and INFISICAL_PROJECT_ID must be set"
        exit 1
    fi

    local ENV="${INFISICAL_ENVIRONMENT:-prod}"

    # Build infisical command
    local INFISICAL_CMD="infisical export --token=$INFISICAL_TOKEN --projectId=$INFISICAL_PROJECT_ID --env=$ENV"
    if [ -n "${INFISICAL_API_URL:-}" ]; then
        INFISICAL_CMD="$INFISICAL_CMD --domain=$INFISICAL_API_URL"
    fi

    # Test connection and load secrets
    log_info "Testing Infisical connection..."
    local SECRETS
    SECRETS=$($INFISICAL_CMD --format=dotenv 2>/dev/null) || {
        log_error "Failed to connect to Infisical"
        exit 1
    }

    # Parse secrets safely (line by line, validate KEY=VALUE format)
    while IFS='=' read -r key value; do
        # Skip empty lines and comments
        [[ -z "$key" || "$key" =~ ^# ]] && continue
        # Validate key is a valid shell variable name
        if [[ "$key" =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ ]]; then
            export "$key=$value"
        else
            log_warn "Skipping invalid key format: $key"
        fi
    done <<< "$SECRETS"

    # Map to BAW_ variables
    export BAW_DB_PASSWORD="${ORACLE_DB_PASSWORD:-${oracle_db_password:-}}"
    export BAW_APEX_ADMIN_PASSWORD="${ORACLE_APEX_ADMIN_PASSWORD:-${oracle_apex_admin_password:-}}"
    export BAW_APEX_PUBLIC_USER_PASSWORD="${ORACLE_APEX_PUBLIC_USER_PASSWORD:-${oracle_apex_public_user_password:-$BAW_APEX_ADMIN_PASSWORD}}"
    export BAW_APEX_LISTENER_PASSWORD="${ORACLE_APEX_LISTENER_PASSWORD:-${oracle_apex_listener_password:-$BAW_APEX_ADMIN_PASSWORD}}"
    export BAW_APEX_REST_PUBLIC_USER_PASSWORD="${ORACLE_APEX_REST_PUBLIC_USER_PASSWORD:-${oracle_apex_rest_public_user_password:-$BAW_APEX_ADMIN_PASSWORD}}"

    # Validate
    if [ -z "$BAW_DB_PASSWORD" ]; then
        log_error "Missing required secret: oracle_db_password"
        exit 1
    fi

    log_success "Secrets loaded from Infisical"
}

################################################################################
# Create Podman secrets
################################################################################
create_podman_secrets() {
    log_info "Creating Podman secrets..."

    # Function to create a single secret
    create_secret() {
        local name="$1"
        local value="$2"

        # Remove existing secret if exists
        podman secret rm "${SECRET_PREFIX}_${name}" 2>/dev/null || true

        # Create new secret
        echo -n "$value" | podman secret create "${SECRET_PREFIX}_${name}" -

        log_info "Created secret: ${SECRET_PREFIX}_${name}"
    }

    # Create all secrets
    create_secret "db_password" "$BAW_DB_PASSWORD"
    create_secret "apex_admin_password" "$BAW_APEX_ADMIN_PASSWORD"
    create_secret "apex_public_user_password" "$BAW_APEX_PUBLIC_USER_PASSWORD"
    create_secret "apex_listener_password" "$BAW_APEX_LISTENER_PASSWORD"
    create_secret "apex_rest_public_user_password" "$BAW_APEX_REST_PUBLIC_USER_PASSWORD"

    # Create Oracle encrypted password for official image
    create_oracle_encrypted_password

    log_success "Podman secrets created"
}

################################################################################
# Create Oracle encrypted password
################################################################################
create_oracle_encrypted_password() {
    log_info "Creating Oracle encrypted password..."

    local TEMP_DIR=$(mktemp -d)
    trap "rm -rf $TEMP_DIR" EXIT

    # Generate RSA key pair
    openssl genrsa -out "$TEMP_DIR/oracle_key.pem" 2048 2>/dev/null
    openssl rsa -in "$TEMP_DIR/oracle_key.pem" -pubout -out "$TEMP_DIR/oracle_key.pub" 2>/dev/null

    # Encrypt the database password
    echo -n "$BAW_DB_PASSWORD" | \
        openssl pkeyutl -encrypt -pubin -inkey "$TEMP_DIR/oracle_key.pub" | \
        base64 -w0 > "$TEMP_DIR/oracle_pwd.enc"

    # Create Podman secrets
    podman secret rm "${SECRET_PREFIX}_oracle_pwd" 2>/dev/null || true
    podman secret rm "${SECRET_PREFIX}_oracle_pwd_privkey" 2>/dev/null || true

    cat "$TEMP_DIR/oracle_pwd.enc" | podman secret create "${SECRET_PREFIX}_oracle_pwd" -
    cat "$TEMP_DIR/oracle_key.pem" | podman secret create "${SECRET_PREFIX}_oracle_pwd_privkey" -

    log_success "Oracle encrypted password created"
}

################################################################################
# Verify secrets
################################################################################
verify_secrets() {
    log_info "Verifying Podman secrets..."

    local EXPECTED_SECRETS=(
        "${SECRET_PREFIX}_db_password"
        "${SECRET_PREFIX}_apex_admin_password"
        "${SECRET_PREFIX}_apex_public_user_password"
        "${SECRET_PREFIX}_apex_listener_password"
        "${SECRET_PREFIX}_apex_rest_public_user_password"
        "${SECRET_PREFIX}_oracle_pwd"
        "${SECRET_PREFIX}_oracle_pwd_privkey"
    )

    local ALL_EXIST=true
    for secret in "${EXPECTED_SECRETS[@]}"; do
        if podman secret inspect "$secret" &>/dev/null; then
            log_success "Secret exists: $secret"
        else
            log_error "Missing secret: $secret"
            ALL_EXIST=false
        fi
    done

    if [ "$ALL_EXIST" = true ]; then
        log_success "All secrets verified"
    else
        log_error "Some secrets are missing!"
        exit 1
    fi
}

################################################################################
# Main
################################################################################
main() {
    log_info "=== Secret Setup Script ==="
    log_info "Provider: $SECRETS_PROVIDER"

    case "$SECRETS_PROVIDER" in
        bitwarden|vaultwarden)
            install_bws
            load_bitwarden_secrets
            ;;
        infisical|infisical-selfhosted)
            install_infisical
            load_infisical_secrets
            ;;
        *)
            log_error "Unsupported secrets provider: $SECRETS_PROVIDER"
            exit 1
            ;;
    esac

    create_podman_secrets
    verify_secrets

    log_success "=== Secret setup complete ==="
}

main "$@"
