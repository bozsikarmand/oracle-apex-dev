#!/bin/bash
################################################################################
# Oracle APEX Development Environment - Easy Installer
# Simple installer: choose options and everything happens automatically
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

################################################################################
# ARGUMENT PARSING
################################################################################
CLEAN_VOLUMES=false
NO_CACHE=true  # Always use --no-cache for builds (kept for compatibility)

show_help() {
    echo "Oracle APEX Development Environment - Installer"
    echo ""
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Options:"
    echo "  --clean     Remove existing Oracle data volumes before installation"
    echo "              (performs a completely fresh install)"
    echo "  --no-cache  Force rebuild of container images (default, kept for compatibility)"
    echo "  --help      Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0              # Normal installation (preserves existing data)"
    echo "  $0 --clean      # Fresh installation (removes all data)"
    echo ""
    exit 0
}

for arg in "$@"; do
    case $arg in
        --clean)
            CLEAN_VOLUMES=true
            shift
            ;;
        --no-cache)
            # shellcheck disable=SC2034
            NO_CACHE=true  # Already default, but accept for compatibility
            shift
            ;;
        --help|-h)
            show_help
            ;;
        *)
            echo "Unknown option: $arg"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
done

# Check if we're on a TTY BEFORE any redirections
# This must happen before exec to correctly detect terminal
if [ -t 1 ]; then
    IS_TTY=true
else
    IS_TTY=false
fi

# Colors - always define them, the exec redirection will handle stripping for log
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

################################################################################
# LOGGING SETUP - Capture all output from start to finish
################################################################################
mkdir -p "${SCRIPT_DIR}/log"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
LOG_FILE="${SCRIPT_DIR}/log/install_${TIMESTAMP}.log"
ERROR_LOG_FILE="${SCRIPT_DIR}/log/install_${TIMESTAMP}_errors.log"

# Create log files
touch "$LOG_FILE" "$ERROR_LOG_FILE"

# Set up logging - terminal gets colors, log file gets stripped output in real-time
# tee splits output: terminal sees colors, sed strips colors before writing to log
exec > >(tee >(sed -u 's/\x1b\[[0-9;]*m//g; s/\x1b\[H\x1b\[2J\x1b\[3J//g' >> "$LOG_FILE")) 2>&1

# If not a terminal, disable colors
if [ "$IS_TTY" != true ]; then
    RED='' GREEN='' YELLOW='' BLUE='' CYAN='' BOLD='' NC=''
fi

# Log function for structured logging
log_entry() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo "[${timestamp}] [${level}] ${message}" >> "$LOG_FILE"

    # Also write errors/warnings to error log
    if [[ "$level" == "ERROR" ]] || [[ "$level" == "WARN" ]] || [[ "$level" == "FATAL" ]]; then
        echo "[${timestamp}] [${level}] ${message}" >> "$ERROR_LOG_FILE"
    fi
}

# Log user selection
log_selection() {
    local step="$1"
    local selection="$2"
    log_entry "SELECT" "STEP ${step}: ${selection}"
}

# Function to filter errors from log file and write to error log (run at end)
filter_errors_from_log() {
    # General error patterns
    grep -iE '(error|failed|fatal|exception|denied|cannot|unable|not found|no such|permission|refused|timeout|killed|oom|out of memory|segfault|panic|abort|warning|warn|could not)' "$LOG_FILE" 2>/dev/null | while read -r line; do
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] $line" >> "$ERROR_LOG_FILE"
    done
    # Oracle-specific error codes
    grep -E '(ORA-[0-9]+|SP2-[0-9]+|PLS-[0-9]+|TNS-[0-9]+|IMP-[0-9]+|EXP-[0-9]+|RMAN-[0-9]+|DRG-[0-9]+|NZE-[0-9]+|PCB-[0-9]+|PCC-[0-9]+|QSM-[0-9]+|UDE-[0-9]+|UDI-[0-9]+|JZN-[0-9]+|KUP-[0-9]+|LPX-[0-9]+|AMD-[0-9]+|DIA-[0-9]+|LCD-[0-9]+|OCI-[0-9]+|CLST-[0-9]+|PRCT-[0-9]+|PROT-[0-9]+|PRVG-[0-9]+|CLSR-[0-9]+|PROCL-[0-9]+|ACFS-[0-9]+|ADVM-[0-9]+)' "$LOG_FILE" 2>/dev/null | while read -r line; do
        echo "[$(date '+%Y-%m-%d %H:%M:%S')] [ORACLE] $line" >> "$ERROR_LOG_FILE"
    done
}

# Write log header
{
    echo "================================================================================"
    echo "Oracle APEX Development Environment - Installation Log"
    echo "Started: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Log file: ${LOG_FILE}"
    echo "Error log: ${ERROR_LOG_FILE}"
    echo "Script directory: ${SCRIPT_DIR}"
    echo "User: $(whoami)"
    echo "Hostname: $(hostname)"
    echo "================================================================================"
    echo ""
}

log_entry "INFO" "Installation started"

################################################################################
# ENVIRONMENT FILE INITIALIZATION
################################################################################
# Function to ensure a variable exists in .env file
# Usage: ensure_env_var "VAR_NAME" "default_value"
ensure_env_var() {
    local var_name="$1"
    local default_value="${2:-}"

    if [ ! -f ".env" ]; then
        touch ".env"
    fi

    if ! grep -q "^${var_name}=" .env 2>/dev/null; then
        echo "${var_name}=${default_value}" >> .env
        log_entry "INFO" "Added ${var_name} to .env"
    fi
}

# Function to set a variable in .env file (creates if not exists, updates if exists)
# Usage: set_env_var "VAR_NAME" "value"
set_env_var() {
    local var_name="$1"
    local value="$2"

    if [ ! -f ".env" ]; then
        touch ".env"
    fi

    # Escape $ as $$ for docker-compose (prevents variable interpolation)
    local env_value
    env_value="${value//\$/\$\$}"

    # Escape special characters in value for sed
    local escaped_value
    escaped_value=$(printf '%s\n' "$env_value" | sed -e 's/[\/&]/\\&/g')

    if grep -q "^${var_name}=" .env 2>/dev/null; then
        # Variable exists, update it
        sed -i "s/^${var_name}=.*/${var_name}=${escaped_value}/" .env
    else
        # Variable doesn't exist, add it
        echo "${var_name}=${env_value}" >> .env
    fi
    log_entry "INFO" "Set ${var_name} in .env"
}

################################################################################
# PASSWORD VALIDATION
################################################################################
# Oracle forbidden characters - these will cause DBCA to fail
ORACLE_FORBIDDEN_CHARS='=+\\/'"'"'"`@ '

# Function to validate password for Oracle compatibility
# Returns 0 if valid, 1 if invalid (with error message printed)
validate_oracle_password() {
    local password="$1"
    local name="${2:-Password}"  # Optional name for error messages

    if [ ${#password} -lt 12 ]; then
        echo -e "${RED}Error: $name must be at least 12 characters${NC}"
        return 1
    fi
    if ! echo "$password" | grep -q '[A-Z]'; then
        echo -e "${RED}Error: $name must contain at least 1 uppercase letter${NC}"
        return 1
    fi
    if ! echo "$password" | grep -q '[a-z]'; then
        echo -e "${RED}Error: $name must contain at least 1 lowercase letter${NC}"
        return 1
    fi
    if ! echo "$password" | grep -q '[0-9]'; then
        echo -e "${RED}Error: $name must contain at least 1 number${NC}"
        return 1
    fi
    if ! echo "$password" | grep -q '[!@#$%^&*()_-]'; then
        echo -e "${RED}Error: $name must contain at least 1 special character (!@#\$%^&*()_-)${NC}"
        return 1
    fi
    # Check for forbidden characters that Oracle doesn't accept
    if echo "$password" | grep -q '[=+\\/'"'"'"`@ ]'; then
        echo -e "${RED}Error: $name contains forbidden characters (= + \\ / ' \" \` @ space)${NC}"
        echo -e "${YELLOW}Tip: Update your password in Bitwarden to use only: !@#\$%^&*()_-${NC}"
        return 1
    fi
    return 0
}

################################################################################
# PODMAN SECRETS MANAGEMENT
################################################################################
SECRET_PREFIX="apex-dev"
ORACLE_SECRETS_DIR="${HOME}/.oracle-secrets"

# Function to create a podman secret
# Usage: create_podman_secret "secret_name" "value"
create_podman_secret() {
    local name="${SECRET_PREFIX}_$1"
    local value="$2"

    if [ -z "$value" ]; then
        log_entry "WARN" "Empty value for secret $name, skipping"
        return 1
    fi

    # Remove existing secret if it exists
    podman secret rm "$name" 2>/dev/null || true

    # Create new secret
    if echo -n "$value" | podman secret create "$name" - >/dev/null 2>&1; then
        log_entry "INFO" "Created podman secret: $name"
        return 0
    else
        log_entry "ERROR" "Failed to create podman secret: $name"
        return 1
    fi
}

# Function to create Oracle encrypted secrets (oracle_pwd and oracle_pwd_privkey)
# This is required by the official Oracle Container Registry image
# See: https://container-registry.oracle.com documentation
create_oracle_encrypted_secrets() {
    local password="$1"

    log_entry "INFO" "Creating Oracle encrypted secrets..."
    echo "Creating Oracle encrypted secrets (oracle_pwd, oracle_pwd_privkey)..."

    # Create secrets directory
    mkdir -p "$ORACLE_SECRETS_DIR"
    chmod 700 "$ORACLE_SECRETS_DIR"

    # Generate RSA key pair if not exists or regenerate for new password
    local key_priv="$ORACLE_SECRETS_DIR/key.pem"
    local key_pub="$ORACLE_SECRETS_DIR/key.pub"
    local pwd_file="$ORACLE_SECRETS_DIR/pwdfile.txt"
    local pwd_enc="$ORACLE_SECRETS_DIR/pwdfile.enc"

    # Always regenerate keys for fresh encryption
    log_entry "INFO" "Generating RSA key pair..."
    openssl genrsa -out "$key_priv" 2048 2>/dev/null
    openssl rsa -in "$key_priv" -out "$key_pub" -pubout 2>/dev/null
    chmod 600 "$key_priv" "$key_pub"

    # Write password to temp file and encrypt
    echo -n "$password" > "$pwd_file"
    chmod 600 "$pwd_file"

    # Encrypt password with public key
    if openssl pkeyutl -in "$pwd_file" -out "$pwd_enc" -pubin -inkey "$key_pub" -encrypt 2>/dev/null; then
        log_entry "INFO" "Password encrypted successfully"
    else
        log_entry "ERROR" "Failed to encrypt password"
        rm -f "$pwd_file"
        return 1
    fi

    # Securely delete plaintext password file
    rm -f "$pwd_file"

    # Remove existing Oracle secrets
    podman secret rm oracle_pwd 2>/dev/null || true
    podman secret rm oracle_pwd_privkey 2>/dev/null || true

    # Create podman secrets for Oracle
    if podman secret create oracle_pwd "$pwd_enc" >/dev/null 2>&1; then
        log_entry "INFO" "Created podman secret: oracle_pwd (encrypted)"
    else
        log_entry "ERROR" "Failed to create oracle_pwd secret"
        return 1
    fi

    # Oracle expects the PRIVATE key with name "oracle_pwd_privkey" (no underscore before "key")
    if podman secret create oracle_pwd_privkey "$key_priv" >/dev/null 2>&1; then
        log_entry "INFO" "Created podman secret: oracle_pwd_privkey"
    else
        log_entry "ERROR" "Failed to create oracle_pwd_privkey secret"
        return 1
    fi

    # Clean up local files (secrets are now in podman)
    rm -f "$pwd_enc"
    # Keep keys for potential debugging, but they're also in podman secrets

    echo -e "${GREEN}✓${NC} Oracle encrypted secrets created"
    return 0
}


# Function to create all secrets from collected passwords
# Expects: DB_PASSWORD, APEX_PASSWORD, APEX_PUBLIC_USER_PASSWORD, etc.
create_all_podman_secrets() {
    log_entry "INFO" "Creating podman secrets..."
    echo "Creating podman secrets..."

    local failed=0

    # Create project-specific secrets (apex-dev_ prefix)
    create_podman_secret "db_password" "$DB_PASSWORD" || ((failed++))
    create_podman_secret "apex_admin_password" "$APEX_PASSWORD" || ((failed++))
    create_podman_secret "apex_public_user_password" "${APEX_PUBLIC_USER_PASSWORD:-$APEX_PASSWORD}" || ((failed++))
    create_podman_secret "apex_listener_password" "${APEX_LISTENER_PASSWORD:-$APEX_PASSWORD}" || ((failed++))
    create_podman_secret "apex_rest_public_user_password" "${APEX_REST_PUBLIC_USER_PASSWORD:-$APEX_PASSWORD}" || ((failed++))
    create_podman_secret "dev_password" "${DEV_PASSWORD:-$DB_PASSWORD}" || ((failed++))
    create_podman_secret "workspace_password" "${WORKSPACE_PASSWORD:-$DB_PASSWORD}" || ((failed++))
    create_podman_secret "lib_password" "${LIB_PASSWORD:-$DB_PASSWORD}" || ((failed++))
    create_podman_secret "lib_log_password" "${LIB_LOG_PASSWORD:-$DB_PASSWORD}" || ((failed++))

    # Create Oracle encrypted secrets (oracle_pwd + oracle_pwd_privkey)
    # All database images now support encrypted secrets:
    # - Registry images: native support
    # - GitHub/project-built images: wrapper layer adds decryption support
    create_oracle_encrypted_secrets "$DB_PASSWORD" || ((failed++))

    if [ $failed -eq 0 ]; then
        echo -e "${GREEN}✓${NC} All podman secrets created successfully"
        log_entry "INFO" "All podman secrets created successfully"
    else
        echo -e "${YELLOW}⚠${NC} Some secrets failed to create ($failed failures)"
        log_entry "WARN" "Some secrets failed to create ($failed failures)"
    fi

    return $failed
}

# Function to list project secrets
list_podman_secrets() {
    echo "Project secrets (prefix: ${SECRET_PREFIX}_):"
    podman secret ls --format "table {{.Name}}\t{{.CreatedAt}}" | grep "^${SECRET_PREFIX}_" || echo "  No secrets found"
}

# Function to delete all project secrets
delete_podman_secrets() {
    log_entry "INFO" "Deleting existing podman secrets..."
    local secrets
    secrets=$(podman secret ls --format "{{.Name}}" | grep "^${SECRET_PREFIX}_" || true)
    if [ -n "$secrets" ]; then
        echo "$secrets" | xargs -r podman secret rm 2>/dev/null || true
        log_entry "INFO" "Deleted existing podman secrets"
    fi

    # Also delete Oracle encrypted secrets
    podman secret rm oracle_pwd 2>/dev/null || true
    podman secret rm oracle_pwd_privkey 2>/dev/null || true
    log_entry "INFO" "Deleted Oracle encrypted secrets"
}

# Initialize .env file with required variables if they don't exist
initialize_env_file() {
    log_entry "INFO" "Initializing .env file..."

    # If .env doesn't exist, create it from .env.example
    if [ ! -f ".env" ]; then
        if [ -f ".env.example" ]; then
            log_entry "INFO" "Creating .env from .env.example"
            cp .env.example .env
            echo -e "${GREEN}✓${NC} Created .env from .env.example"
        else
            log_entry "ERROR" "Neither .env nor .env.example found!"
            echo -e "${RED}Error: .env file not found!${NC}"
            echo ""
            echo "Please create a .env file first. You can:"
            echo "  1. Copy .env.example to .env:  cp .env.example .env"
            echo "  2. Download it from the repository"
            echo ""
            exit 1
        fi
    fi

    # Ensure critical variables exist (with empty defaults - will be set later)
    ensure_env_var "ENV_TIME_ZONE" "Europe/Budapest"
    ensure_env_var "ENV_DB_SID" "FREE"
    ensure_env_var "ENV_DB_SERVICE" "FREEPDB1"
    ensure_env_var "ENV_DB_PASSWORD" ""
    ensure_env_var "ENV_DB_DEFAULT_PASSWORD" ""
    ensure_env_var "ENV_APEX_ADMIN_PASSWORD" ""
    ensure_env_var "ENV_APEX_ADMIN_EMAIL" "admin@localhost"
    ensure_env_var "ENV_APEX_EMAIL" "admin@localhost"
    ensure_env_var "ENV_APEX_PUBLIC_USER_PASSWORD" ""
    ensure_env_var "ENV_APEX_LISTENER_PASSWORD" ""
    ensure_env_var "ENV_APEX_REST_PUBLIC_USER_PASSWORD" ""
    ensure_env_var "ENV_APEX_DEFAULT_WORKSPACE" "DEV_WORKSPACE"
    ensure_env_var "ENV_ORDS_DEPLOYMENT_MODE" "standalone"
    ensure_env_var "ENV_SECRETS_PROVIDER" "env"
    ensure_env_var "ENV_TOMCAT_VERSION" "9.0.113"
    ensure_env_var "ENV_INSTALL_APEX" "true"
    ensure_env_var "ENV_DOCKERFILE" "containers/server/Dockerfile"
    ensure_env_var "ENV_OL_VERSION" "9"
    ensure_env_var "ENV_JAVA_VERSION" "17"

    log_entry "INFO" ".env file initialized"
}

# Initialize .env file before proceeding
initialize_env_file

clear
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║     Oracle APEX Development Environment - Easy Installer         ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
echo ""

################################################################################
# Step 1: Base Image Selection
################################################################################
echo -e "${BLUE}[1/5]${NC} ${BOLD}Base Image Selection${NC}"
echo ""
echo "Which Oracle Linux version would you like to use?"
echo ""
echo -e "  ${CYAN}1)${NC} Oracle Linux 8 - stable, long-term support"
echo -e "  ${CYAN}2)${NC} Oracle Linux 9 - modern, recommended"
echo -e "  ${CYAN}3)${NC} Oracle Linux 10 - latest"
echo ""

log_entry "INFO" "STEP 1: Base Image Selection"
while true; do
    read -r -p "Selection [1-3]: " BASE_IMAGE_CHOICE
    case $BASE_IMAGE_CHOICE in
        1) OL_VERSION="8"; JAVA_VERSION="17"; break ;;
        2) OL_VERSION="9"; JAVA_VERSION="17"; break ;;
        3) OL_VERSION="10"; JAVA_VERSION="21"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-3.${NC}" ;;
    esac
done

# Use parameterized Dockerfile
DOCKERFILE="containers/server/Dockerfile"

log_selection "1" "Oracle Linux: ${OL_VERSION}, Java: ${JAVA_VERSION}"
echo ""
echo -e "${GREEN}✓${NC} Selected Oracle Linux ${OL_VERSION} with Java ${JAVA_VERSION}"

################################################################################
# Step 2: Database Image Source Selection
################################################################################
echo ""
echo -e "${BLUE}[2/7]${NC} ${BOLD}Database Image Source${NC}"
echo ""
echo "Where should the Oracle Database image come from?"
echo ""
echo -e "  ${CYAN}1)${NC} Oracle Container Registry - pre-built, fastest (recommended)"
echo -e "  ${CYAN}2)${NC} Build from Oracle GitHub - full transparency, auditable source"
echo -e "  ${CYAN}3)${NC} Build from project Dockerfile - customized build"
echo ""

log_entry "INFO" "STEP 2: Database Image Source Selection"
while true; do
    read -r -p "Selection [1-3]: " DB_SOURCE_CHOICE
    case $DB_SOURCE_CHOICE in
        1) DB_SOURCE="registry"; break ;;
        2) DB_SOURCE="oracle-github"; break ;;
        3) DB_SOURCE="project-dockerfile"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-3.${NC}" ;;
    esac
done

log_selection "2" "Database source: ${DB_SOURCE}"
echo ""
echo -e "${GREEN}✓${NC} Selected source: $DB_SOURCE"

################################################################################
# Step 3: Database Version Selection
################################################################################
echo ""
echo -e "${BLUE}[3/7]${NC} ${BOLD}Database Version Selection${NC}"
echo ""
echo "Which Oracle Database version would you like to use?"
echo ""
echo -e "  ${CYAN}1)${NC} Oracle 19c - long-term support, most compatible"
echo -e "  ${CYAN}2)${NC} Oracle 21c - innovation release"
echo -e "  ${CYAN}3)${NC} Oracle 23ai - AI features, recommended"
echo -e "  ${CYAN}4)${NC} Oracle 26ai - latest, cutting-edge"
echo ""

log_entry "INFO" "STEP 3: Database Version Selection"
while true; do
    read -r -p "Selection [1-4]: " DB_VERSION_CHOICE
    case $DB_VERSION_CHOICE in
        1) DB_VERSION="19c"; DB_SID="ORCLCDB"; DB_PDB="ORCLPDB1"; break ;;
        2) DB_VERSION="21c"; DB_SID="XE"; DB_PDB="XEPDB1"; break ;;
        3) DB_VERSION="23ai"; DB_SID="FREE"; DB_PDB="FREEPDB1"; break ;;
        4) DB_VERSION="26ai"; DB_SID="FREE"; DB_PDB="FREEPDB1"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-4.${NC}" ;;
    esac
done

# Set DB_IMAGE based on source and version
case $DB_SOURCE in
    registry)
        case $DB_VERSION in
            19c) DB_IMAGE="container-registry.oracle.com/database/enterprise:19.3.0.0" ;;
            21c) DB_IMAGE="container-registry.oracle.com/database/express:21.3.0-xe" ;;
            23ai) DB_IMAGE="container-registry.oracle.com/database/free:23.6.0.24.10" ;;
            26ai) DB_IMAGE="container-registry.oracle.com/database/free:latest" ;;
        esac
        ;;
    oracle-github)
        # Will be built from Oracle's official GitHub Dockerfiles
        DB_IMAGE="oracle-db-official:${DB_VERSION}"
        BUILD_DB_FROM_GITHUB="true"
        ;;
    project-dockerfile)
        # Will be built using project's Dockerfile
        DB_IMAGE="oracle-db-custom:${DB_VERSION}"
        BUILD_DB_FROM_PROJECT="true"
        ;;
esac

log_selection "3" "Database: Oracle ${DB_VERSION}, Image: ${DB_IMAGE}, SID: ${DB_SID}, PDB: ${DB_PDB}"
echo ""
echo -e "${GREEN}✓${NC} Selected database: Oracle $DB_VERSION"

################################################################################
# Step 4: Secret Provider Selection
################################################################################
echo ""
echo -e "${BLUE}[4/7]${NC} ${BOLD}Password Management Selection${NC}"
echo ""
echo "How would you like to provide passwords?"
echo ""
echo -e "  ${CYAN}1)${NC} Interactive entry (type now)"
echo -e "  ${CYAN}2)${NC} Bitwarden Secrets Manager (cloud)"
echo -e "  ${CYAN}3)${NC} Bitwarden Secrets Manager (self-hosted)"
echo -e "  ${CYAN}4)${NC} Infisical (cloud)"
echo -e "  ${CYAN}5)${NC} Infisical (self-hosted)"
echo ""

log_entry "INFO" "STEP 4: Secret Provider Selection"
while true; do
    read -r -p "Selection [1-5]: " SECRET_CHOICE
    case $SECRET_CHOICE in
        1) SECRET_PROVIDER="manual"; break ;;
        2) SECRET_PROVIDER="bitwarden"; break ;;
        3) SECRET_PROVIDER="bitwarden-selfhosted"; break ;;
        4) SECRET_PROVIDER="infisical"; break ;;
        5) SECRET_PROVIDER="infisical-selfhosted"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-5.${NC}" ;;
    esac
done

log_selection "4" "Secret provider: ${SECRET_PROVIDER}"
echo ""
echo -e "${GREEN}✓${NC} Selected provider: $SECRET_PROVIDER"

################################################################################
# Step 5: ORDS Deployment Mode
################################################################################
echo ""
echo -e "${BLUE}[5/7]${NC} ${BOLD}ORDS Deployment Mode${NC}"
echo ""
echo "Which mode would you like to use?"
echo ""
echo -e "  ${CYAN}1)${NC} Standalone ORDS (Jetty) - simpler, recommended"
echo -e "  ${CYAN}2)${NC} Tomcat - if you have Tomcat experience"
echo ""

log_entry "INFO" "STEP 5: ORDS Deployment Mode Selection"
while true; do
    read -r -p "Selection [1-2]: " ORDS_CHOICE
    case $ORDS_CHOICE in
        1) ORDS_MODE="standalone"; break ;;
        2) ORDS_MODE="tomcat"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter 1 or 2.${NC}" ;;
    esac
done

log_selection "5" "ORDS mode: ${ORDS_MODE}"
echo ""
echo -e "${GREEN}✓${NC} ORDS mode: $ORDS_MODE"

# Tomcat version selection (if tomcat mode)
if [ "$ORDS_MODE" == "tomcat" ]; then
    echo ""
    echo -e "${BOLD}Tomcat Version Selection${NC}"
    echo ""
    echo -e "${YELLOW}Note: ORDS uses javax.servlet API, which is only compatible with Tomcat 9.${NC}"
    echo -e "${YELLOW}Tomcat 10+ uses jakarta.servlet and will NOT work with ORDS!${NC}"
    echo ""
    # Force Tomcat 9 for ORDS compatibility (javax.servlet vs jakarta.servlet)
    TOMCAT_VERSION="9.0.113"
    log_entry "INFO" "Tomcat version: ${TOMCAT_VERSION} (forced for ORDS compatibility)"
    echo -e "${GREEN}✓${NC} Tomcat version: $TOMCAT_VERSION (forced for ORDS compatibility)"
else
    TOMCAT_VERSION="${ENV_TOMCAT_VERSION:-9.0.113}"
fi

################################################################################
# Step 6: Reverse Proxy Selection
################################################################################
echo ""
echo -e "${BLUE}[6/10]${NC} ${BOLD}Reverse Proxy Selection${NC}"
echo ""
echo "Select a reverse proxy for trusted HTTPS (no browser warnings):"
echo ""
echo -e "  ${CYAN}1)${NC} Traefik (Recommended)"
echo -e "     ${DIM}- Enterprise-ready, auto-discovery, dashboard${NC}"
echo -e "     ${DIM}- Best for Docker/Kubernetes production${NC}"
echo ""
echo -e "  ${CYAN}2)${NC} Caddy"
echo -e "     ${DIM}- Simple configuration, automatic localhost HTTPS${NC}"
echo -e "     ${DIM}- Best for local development${NC}"
echo ""
echo -e "  ${CYAN}3)${NC} Nginx Proxy Manager"
echo -e "     ${DIM}- Web UI for configuration, no config files${NC}"
echo -e "     ${DIM}- Best for users who prefer visual setup${NC}"
echo ""

log_entry "INFO" "STEP 6: Reverse Proxy Selection"
while true; do
    read -r -p "Selection [1-3]: " PROXY_CHOICE
    case $PROXY_CHOICE in
        1) PROXY_TYPE="traefik"; break ;;
        2) PROXY_TYPE="caddy"; break ;;
        3) PROXY_TYPE="npm"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter 1, 2, or 3.${NC}" ;;
    esac
done

log_selection "6" "Reverse proxy: ${PROXY_TYPE}"
echo ""
case $PROXY_TYPE in
    traefik)
        echo -e "${GREEN}✓${NC} Traefik selected - Dashboard at https://localhost:8080"
        ;;
    caddy)
        echo -e "${GREEN}✓${NC} Caddy selected - Simple localhost HTTPS"
        ;;
    npm)
        echo -e "${GREEN}✓${NC} Nginx Proxy Manager selected - Admin at http://localhost:81"
        echo -e "${YELLOW}Note:${NC} First login: admin@example.com / changeme"
        ;;
esac

# Save proxy setting to .env
set_env_var "ENV_PROXY_TYPE" "$PROXY_TYPE"

################################################################################
# Step 7: Collect Secrets (if manual)
################################################################################
log_entry "INFO" "STEP 7: Secrets/Password Collection"
if [ "$SECRET_PROVIDER" == "manual" ]; then
    log_entry "INFO" "Manual password entry mode"
    echo ""
    echo -e "${BOLD}Password Entry${NC}"
    echo ""
    echo "Oracle password requirements:"
    echo "  - Minimum 12 characters"
    echo "  - At least 1 uppercase letter (A-Z)"
    echo "  - At least 1 lowercase letter (a-z)"
    echo "  - At least 1 number (0-9)"
    echo "  - At least 1 special character (!@#\$%^&*()_-)"
    echo "  - NO forbidden characters: = + \\ / ' \" \` @ spaces"
    echo ""

    # Database password
    while true; do
        read -r -s -p "Oracle Database SYS password: " DB_PASSWORD
        echo ""

        # Validate
        if [ ${#DB_PASSWORD} -lt 12 ]; then
            echo -e "${RED}Error: Minimum 12 characters required${NC}"
            continue
        fi
        if ! echo "$DB_PASSWORD" | grep -q '[A-Z]'; then
            echo -e "${RED}Error: At least 1 uppercase letter required${NC}"
            continue
        fi
        if ! echo "$DB_PASSWORD" | grep -q '[a-z]'; then
            echo -e "${RED}Error: At least 1 lowercase letter required${NC}"
            continue
        fi
        if ! echo "$DB_PASSWORD" | grep -q '[0-9]'; then
            echo -e "${RED}Error: At least 1 number required${NC}"
            continue
        fi
        if ! echo "$DB_PASSWORD" | grep -q '[!@#$%^&*()_-]'; then
            echo -e "${RED}Error: At least 1 special character required (!@#\$%^&*()_-)${NC}"
            continue
        fi
        # Check for forbidden characters that Oracle doesn't accept
        if echo "$DB_PASSWORD" | grep -q '[=+\\/'"'"'"`@ ]'; then
            echo -e "${RED}Error: Password contains forbidden characters (= + \\ / ' \" \` @ space)${NC}"
            continue
        fi

        read -r -s -p "Confirm password: " DB_PASSWORD_CONFIRM
        echo ""

        if [ "$DB_PASSWORD" != "$DB_PASSWORD_CONFIRM" ]; then
            echo -e "${RED}Passwords do not match!${NC}"
            continue
        fi

        break
    done
    log_entry "INFO" "Database password set (masked)"
    echo -e "${GREEN}✓${NC} Database password set"

    # APEX Admin password
    echo ""
    while true; do
        read -r -s -p "APEX Admin password: " APEX_PASSWORD
        echo ""

        # Validate
        if [ ${#APEX_PASSWORD} -lt 12 ]; then
            echo -e "${RED}Error: Minimum 12 characters required${NC}"
            continue
        fi
        if ! echo "$APEX_PASSWORD" | grep -q '[A-Z]'; then
            echo -e "${RED}Error: At least 1 uppercase letter required${NC}"
            continue
        fi
        if ! echo "$APEX_PASSWORD" | grep -q '[a-z]'; then
            echo -e "${RED}Error: At least 1 lowercase letter required${NC}"
            continue
        fi
        if ! echo "$APEX_PASSWORD" | grep -q '[0-9]'; then
            echo -e "${RED}Error: At least 1 number required${NC}"
            continue
        fi
        if ! echo "$APEX_PASSWORD" | grep -q '[!@#$%^&*()_-]'; then
            echo -e "${RED}Error: At least 1 special character required (!@#\$%^&*()_-)${NC}"
            continue
        fi
        # Check for forbidden characters that Oracle doesn't accept
        if echo "$APEX_PASSWORD" | grep -q '[=+\\/'"'"'"`@ ]'; then
            echo -e "${RED}Error: Password contains forbidden characters (= + \\ / ' \" \` @ space)${NC}"
            continue
        fi

        read -r -s -p "Confirm password: " APEX_PASSWORD_CONFIRM
        echo ""

        if [ "$APEX_PASSWORD" != "$APEX_PASSWORD_CONFIRM" ]; then
            echo -e "${RED}Passwords do not match!${NC}"
            continue
        fi

        break
    done
    log_entry "INFO" "APEX Admin password set (masked)"
    echo -e "${GREEN}✓${NC} APEX Admin password set"

    # APEX Admin Email
    echo ""
    read -r -p "APEX Admin email [admin@localhost]: " APEX_ADMIN_EMAIL
    APEX_ADMIN_EMAIL="${APEX_ADMIN_EMAIL:-admin@localhost}"
    log_entry "INFO" "APEX Admin email: ${APEX_ADMIN_EMAIL}"
    echo -e "${GREEN}✓${NC} Admin email: $APEX_ADMIN_EMAIL"

    # APEX REST User Passwords (optional - advanced)
    echo ""
    echo -e "${BOLD}APEX REST User Passwords (optional - press Enter to use APEX Admin password)${NC}"
    echo ""

    # APEX_PUBLIC_USER password
    read -r -s -p "APEX_PUBLIC_USER password [same as APEX Admin]: " APEX_PUBLIC_USER_PASSWORD
    echo ""
    if [ -z "$APEX_PUBLIC_USER_PASSWORD" ]; then
        APEX_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
        log_entry "INFO" "APEX_PUBLIC_USER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log_entry "INFO" "APEX_PUBLIC_USER password: custom (masked)"
        echo -e "${GREEN}✓${NC} APEX_PUBLIC_USER password set"
    fi

    # APEX_LISTENER password
    read -r -s -p "APEX_LISTENER password [same as APEX Admin]: " APEX_LISTENER_PASSWORD
    echo ""
    if [ -z "$APEX_LISTENER_PASSWORD" ]; then
        APEX_LISTENER_PASSWORD="$APEX_PASSWORD"
        log_entry "INFO" "APEX_LISTENER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log_entry "INFO" "APEX_LISTENER password: custom (masked)"
        echo -e "${GREEN}✓${NC} APEX_LISTENER password set"
    fi

    # APEX_REST_PUBLIC_USER password
    read -r -s -p "APEX_REST_PUBLIC_USER password [same as APEX Admin]: " APEX_REST_PUBLIC_USER_PASSWORD
    echo ""
    if [ -z "$APEX_REST_PUBLIC_USER_PASSWORD" ]; then
        APEX_REST_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
        log_entry "INFO" "APEX_REST_PUBLIC_USER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log_entry "INFO" "APEX_REST_PUBLIC_USER password: custom (masked)"
        echo -e "${GREEN}✓${NC} APEX_REST_PUBLIC_USER password set"
    fi

    # Developer Workspace (optional)
    echo ""
    echo -e "${BOLD}Developer Workspace Setup (optional)${NC}"
    read -r -p "Create developer workspace? [Y/n]: " CREATE_WORKSPACE
    CREATE_WORKSPACE="${CREATE_WORKSPACE:-Y}"

    if [[ "$CREATE_WORKSPACE" =~ ^[Yy]$ ]]; then
        log_entry "INFO" "Developer workspace: creating"
        read -r -p "Workspace name [CENTRAL]: " DEV_WORKSPACE
        DEV_WORKSPACE="${DEV_WORKSPACE:-CENTRAL}"
        log_entry "INFO" "Developer workspace name: ${DEV_WORKSPACE}"

        read -r -p "Developer username [DEVELOPER]: " DEV_USERNAME
        DEV_USERNAME="${DEV_USERNAME:-DEVELOPER}"
        log_entry "INFO" "Developer username: ${DEV_USERNAME}"

        read -r -p "Developer email: " DEV_EMAIL
        while [ -z "$DEV_EMAIL" ]; do
            echo -e "${RED}Email is required${NC}"
            read -r -p "Developer email: " DEV_EMAIL
        done
        log_entry "INFO" "Developer email: ${DEV_EMAIL}"

        echo ""
        echo "Developer password (same requirements as before):"
        while true; do
            read -r -s -p "Developer password: " DEV_PASSWORD
            echo ""

            if [ ${#DEV_PASSWORD} -lt 12 ]; then
                echo -e "${RED}Error: Minimum 12 characters required${NC}"
                continue
            fi
            if ! echo "$DEV_PASSWORD" | grep -q '[A-Z]'; then
                echo -e "${RED}Error: At least 1 uppercase letter required${NC}"
                continue
            fi
            if ! echo "$DEV_PASSWORD" | grep -q '[a-z]'; then
                echo -e "${RED}Error: At least 1 lowercase letter required${NC}"
                continue
            fi
            if ! echo "$DEV_PASSWORD" | grep -q '[0-9]'; then
                echo -e "${RED}Error: At least 1 number required${NC}"
                continue
            fi
            if ! echo "$DEV_PASSWORD" | grep -q '[!@#$%^&*()_-]'; then
                echo -e "${RED}Error: At least 1 special character required (!@#\$%^&*()_-)${NC}"
                continue
            fi
            # Check for forbidden characters that Oracle doesn't accept
            if echo "$DEV_PASSWORD" | grep -q '[=+\\/'"'"'"`@ ]'; then
                echo -e "${RED}Error: Password contains forbidden characters (= + \\ / ' \" \` @ space)${NC}"
                continue
            fi

            read -r -s -p "Confirm password: " DEV_PASSWORD_CONFIRM
            echo ""

            if [ "$DEV_PASSWORD" != "$DEV_PASSWORD_CONFIRM" ]; then
                echo -e "${RED}Passwords do not match!${NC}"
                continue
            fi

            break
        done
        log_entry "INFO" "Developer password set (masked)"
        log_entry "INFO" "Developer workspace configured: ${DEV_WORKSPACE} / ${DEV_USERNAME}"
        echo -e "${GREEN}✓${NC} Developer workspace configured"

        # Save developer settings to .env using set_env_var
        set_env_var "ENV_APEX_DEFAULT_WORKSPACE" "$DEV_WORKSPACE"
        set_env_var "ENV_DEV_WORKSPACE" "$DEV_WORKSPACE"
        set_env_var "ENV_DEV_USERNAME" "$DEV_USERNAME"
        set_env_var "ENV_DEV_EMAIL" "$DEV_EMAIL"
        set_env_var "ENV_DEV_PASSWORD" "$DEV_PASSWORD"
    fi

    # Custom Schema Configuration (for BAW PL/SQL packages)
    echo ""
    echo -e "${BOLD}Custom Schema Configuration (optional)${NC}"
    echo ""
    echo "The custom schema installation requires additional configuration."
    echo "These settings are used for the LIB and LIB_LOG schemas."
    echo ""
    read -r -p "Install custom schema (BAW packages)? [Y/n]: " INSTALL_CUSTOM_SCHEMA
    INSTALL_CUSTOM_SCHEMA="${INSTALL_CUSTOM_SCHEMA:-Y}"

    if [[ "$INSTALL_CUSTOM_SCHEMA" =~ ^[Yy]$ ]]; then
        log_entry "INFO" "Custom schema installation: enabled"
        # Workspace schema name
        echo ""
        read -r -p "Workspace schema name [CENTRAL]: " BAW_WORKSPACE_SCHEMA
        BAW_WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-CENTRAL}"
        log_entry "INFO" "BAW workspace schema: ${BAW_WORKSPACE_SCHEMA}"
        echo -e "${GREEN}✓${NC} Workspace schema: $BAW_WORKSPACE_SCHEMA"

        # Workspace schema password (APEX creates this schema with this password)
        echo ""
        echo "Workspace schema password (press Enter to use Database password):"
        echo "(This is the password for the $BAW_WORKSPACE_SCHEMA Oracle user)"
        read -r -s -p "Workspace password: " BAW_WORKSPACE_PASSWORD
        echo ""
        if [ -z "$BAW_WORKSPACE_PASSWORD" ]; then
            BAW_WORKSPACE_PASSWORD="$DB_PASSWORD"
            log_entry "INFO" "BAW workspace password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log_entry "INFO" "BAW workspace password: custom (masked)"
            echo -e "${GREEN}✓${NC} Workspace password set"
        fi

        # LIB schema password
        echo ""
        echo "LIB schema password (press Enter to use Database password):"
        read -r -s -p "LIB password: " BAW_LIB_PASSWORD
        echo ""
        if [ -z "$BAW_LIB_PASSWORD" ]; then
            BAW_LIB_PASSWORD="$DB_PASSWORD"
            log_entry "INFO" "BAW LIB password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log_entry "INFO" "BAW LIB password: custom (masked)"
            echo -e "${GREEN}✓${NC} LIB password set"
        fi

        # LIB_LOG schema password
        echo ""
        echo "LIB_LOG schema password (press Enter to use Database password):"
        read -r -s -p "LIB_LOG password: " BAW_LIB_LOG_PASSWORD
        echo ""
        if [ -z "$BAW_LIB_LOG_PASSWORD" ]; then
            BAW_LIB_LOG_PASSWORD="$DB_PASSWORD"
            log_entry "INFO" "BAW LIB_LOG password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log_entry "INFO" "BAW LIB_LOG password: custom (masked)"
            echo -e "${GREEN}✓${NC} LIB_LOG password set"
        fi

        # Container name is the PDB name (already selected)
        BAW_CONTAINER_NAME="$DB_PDB"
        log_entry "INFO" "BAW container/PDB name: ${BAW_CONTAINER_NAME}"
        log_entry "INFO" "Custom schema configuration complete"
        echo ""
        echo -e "${GREEN}✓${NC} Container/PDB name: $BAW_CONTAINER_NAME"
        echo -e "${GREEN}✓${NC} Custom schema configuration complete"

        # Save custom schema settings to .env using set_env_var
        set_env_var "ENV_INSTALL_CUSTOM_SCHEMA" "true"
        set_env_var "ENV_BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_SCHEMA"
        set_env_var "ENV_BAW_WORKSPACE_PASSWORD" "$BAW_WORKSPACE_PASSWORD"
        set_env_var "ENV_BAW_LIB_PASSWORD" "$BAW_LIB_PASSWORD"
        set_env_var "ENV_BAW_LIB_LOG_PASSWORD" "$BAW_LIB_LOG_PASSWORD"
        set_env_var "ENV_BAW_CONTAINER_NAME" "$BAW_CONTAINER_NAME"
    else
        # Disable custom schema installation
        log_entry "INFO" "Custom schema installation: skipped"
        set_env_var "ENV_INSTALL_CUSTOM_SCHEMA" "false"
        echo -e "${CYAN}  Custom schema installation skipped${NC}"
    fi

    log_entry "INFO" "Updating .env file with collected configuration"
    # Update .env with passwords using set_env_var function
    set_env_var "ENV_DB_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_DB_DEFAULT_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_APEX_ADMIN_PASSWORD" "$APEX_PASSWORD"
    set_env_var "ENV_APEX_ADMIN_EMAIL" "$APEX_ADMIN_EMAIL"
    set_env_var "ENV_APEX_EMAIL" "$APEX_ADMIN_EMAIL"

    # Update APEX REST user passwords
    set_env_var "ENV_APEX_PUBLIC_USER_PASSWORD" "$APEX_PUBLIC_USER_PASSWORD"
    set_env_var "ENV_APEX_LISTENER_PASSWORD" "$APEX_LISTENER_PASSWORD"
    set_env_var "ENV_APEX_REST_PUBLIC_USER_PASSWORD" "$APEX_REST_PUBLIC_USER_PASSWORD"

    # Set variables for podman secrets
    WORKSPACE_PASSWORD="${BAW_WORKSPACE_PASSWORD:-$DB_PASSWORD}"
    LIB_PASSWORD="${BAW_LIB_PASSWORD:-$DB_PASSWORD}"
    LIB_LOG_PASSWORD="${BAW_LIB_LOG_PASSWORD:-$DB_PASSWORD}"

    # Create podman secrets
    create_all_podman_secrets

elif [ "$SECRET_PROVIDER" == "bitwarden" ] || [ "$SECRET_PROVIDER" == "bitwarden-selfhosted" ]; then
    log_entry "INFO" "Bitwarden Secrets Manager mode"
    echo ""
    echo -e "${BOLD}Bitwarden Secrets Manager Configuration${NC}"
    echo ""

    # Check if bws is installed
    if ! command -v bws &> /dev/null; then
        log_entry "INFO" "Installing bws CLI"
        echo -e "${YELLOW}bws CLI is not installed. Installing...${NC}"
        ./src/scripts/setup/setup-bitwarden.sh
    fi

    read -r -s -p "BWS Access Token: " BWS_ACCESS_TOKEN
    echo ""
    read -r -p "BWS Project ID: " BWS_PROJECT_ID
    log_entry "INFO" "BWS Project ID: ${BWS_PROJECT_ID}"

    if [ "$SECRET_PROVIDER" == "bitwarden-selfhosted" ]; then
        read -r -p "Bitwarden Server URL: " BWS_API_URL
        log_entry "INFO" "Bitwarden self-hosted URL: ${BWS_API_URL}"
        export BWS_API_URL
    fi

    export BWS_ACCESS_TOKEN
    export BWS_PROJECT_ID

    echo ""
    echo "Fetching secrets from Bitwarden..."
    log_entry "INFO" "Fetching secrets from Bitwarden..."

    # Fetch all secrets once for efficiency
    BWS_SECRETS=$(bws secret list 2>/dev/null)
    if [ -z "$BWS_SECRETS" ]; then
        log_entry "ERROR" "Failed to fetch secrets from Bitwarden"
        echo -e "${RED}Error: Failed to connect to Bitwarden!${NC}"
        exit 1
    fi

    # Helper function to get secret by key
    get_bws_secret() {
        echo "$BWS_SECRETS" | jq -r ".[] | select(.key == \"$1\") | .value // empty"
    }

    # Required secrets
    DB_PASSWORD=$(get_bws_secret "oracle_db_password")
    APEX_PASSWORD=$(get_bws_secret "oracle_apex_admin_password")

    if [ -z "$DB_PASSWORD" ] || [ -z "$APEX_PASSWORD" ]; then
        log_entry "ERROR" "Failed to fetch required secrets from Bitwarden"
        echo -e "${RED}Error: Failed to fetch required secrets!${NC}"
        echo "Please verify these secrets exist: oracle_db_password, oracle_apex_admin_password"
        exit 1
    fi

    # Validate passwords for Oracle compatibility
    echo ""
    echo "Validating passwords for Oracle compatibility..."
    if ! validate_oracle_password "$DB_PASSWORD" "Database password"; then
        log_entry "ERROR" "Database password from Bitwarden contains invalid characters"
        echo ""
        echo -e "${RED}Please update oracle_db_password in Bitwarden Secrets Manager${NC}"
        echo "Oracle requires: A-Z, a-z, 0-9, and special chars: !@#\$%^&*()_-"
        echo "Forbidden: = + \\ / ' \" \` @ space"
        exit 1
    fi
    if ! validate_oracle_password "$APEX_PASSWORD" "APEX Admin password"; then
        log_entry "ERROR" "APEX Admin password from Bitwarden contains invalid characters"
        echo ""
        echo -e "${RED}Please update oracle_apex_admin_password in Bitwarden Secrets Manager${NC}"
        echo "Oracle requires: A-Z, a-z, 0-9, and special chars: !@#\$%^&*()_-"
        echo "Forbidden: = + \\ / ' \" \` @ space"
        exit 1
    fi
    echo -e "${GREEN}✓${NC} Passwords validated"

    # Optional secrets - APEX service users (fallback to APEX_PASSWORD)
    APEX_PUBLIC_USER_PASSWORD=$(get_bws_secret "oracle_apex_public_user_password")
    APEX_LISTENER_PASSWORD=$(get_bws_secret "oracle_apex_listener_password")
    APEX_REST_PUBLIC_USER_PASSWORD=$(get_bws_secret "oracle_apex_rest_public_user_password")

    # Optional secrets - Developer workspace
    DEV_USERNAME=$(get_bws_secret "oracle_dev_username")
    DEV_EMAIL=$(get_bws_secret "oracle_apex_dev_email")
    DEV_PASSWORD=$(get_bws_secret "oracle_dev_password")
    DEV_WORKSPACE=$(get_bws_secret "oracle_workspace_name")

    # Optional secrets - Schema passwords (fallback to DB_PASSWORD)
    WORKSPACE_PASSWORD=$(get_bws_secret "oracle_workspace_password")
    LIB_PASSWORD=$(get_bws_secret "oracle_lib_password")
    LIB_LOG_PASSWORD=$(get_bws_secret "oracle_lib_log_password")

    # Optional secrets - Emails
    APEX_ADMIN_EMAIL=$(get_bws_secret "oracle_apex_admin_email")
    APEX_EMAIL=$(get_bws_secret "oracle_apex_email")

    # Set required secrets
    set_env_var "ENV_DB_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_DB_DEFAULT_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_APEX_ADMIN_PASSWORD" "$APEX_PASSWORD"

    # Set optional APEX service user passwords (use APEX_PASSWORD as fallback)
    set_env_var "ENV_APEX_PUBLIC_USER_PASSWORD" "${APEX_PUBLIC_USER_PASSWORD:-$APEX_PASSWORD}"
    set_env_var "ENV_APEX_LISTENER_PASSWORD" "${APEX_LISTENER_PASSWORD:-$APEX_PASSWORD}"
    set_env_var "ENV_APEX_REST_PUBLIC_USER_PASSWORD" "${APEX_REST_PUBLIC_USER_PASSWORD:-$APEX_PASSWORD}"

    # Set developer workspace settings
    [ -n "$DEV_USERNAME" ] && set_env_var "ENV_DEV_USERNAME" "$DEV_USERNAME"
    [ -n "$DEV_EMAIL" ] && set_env_var "ENV_DEV_EMAIL" "$DEV_EMAIL"
    [ -n "$DEV_PASSWORD" ] && set_env_var "ENV_DEV_PASSWORD" "$DEV_PASSWORD"
    [ -n "$DEV_WORKSPACE" ] && set_env_var "ENV_DEV_WORKSPACE" "$DEV_WORKSPACE"
    # Also set workspace schema name (used by install-custom-schema.sh)
    [ -n "$DEV_WORKSPACE" ] && set_env_var "ENV_BAW_WORKSPACE_SCHEMA" "$DEV_WORKSPACE"

    # Set schema passwords (use DB_PASSWORD as fallback)
    set_env_var "ENV_BAW_WORKSPACE_PASSWORD" "${WORKSPACE_PASSWORD:-$DB_PASSWORD}"
    set_env_var "ENV_BAW_LIB_PASSWORD" "${LIB_PASSWORD:-$DB_PASSWORD}"
    set_env_var "ENV_BAW_LIB_LOG_PASSWORD" "${LIB_LOG_PASSWORD:-$DB_PASSWORD}"

    # Set email addresses
    [ -n "$APEX_ADMIN_EMAIL" ] && set_env_var "ENV_APEX_ADMIN_EMAIL" "$APEX_ADMIN_EMAIL"
    [ -n "$APEX_EMAIL" ] && set_env_var "ENV_APEX_EMAIL" "$APEX_EMAIL"

    log_entry "INFO" "Secrets fetched from Bitwarden successfully"
    echo -e "${GREEN}✓${NC} Required secrets fetched and configured"

    # Log which optional secrets were found
    [ -n "$DEV_USERNAME" ] && echo -e "${GREEN}✓${NC} Developer username: $DEV_USERNAME"
    [ -n "$DEV_WORKSPACE" ] && echo -e "${GREEN}✓${NC} Developer workspace: $DEV_WORKSPACE"
    [ -n "$DEV_PASSWORD" ] && echo -e "${GREEN}✓${NC} Developer password configured"
    [ -n "$APEX_PUBLIC_USER_PASSWORD" ] && echo -e "${GREEN}✓${NC} APEX_PUBLIC_USER password configured" || echo -e "${YELLOW}→${NC} APEX_PUBLIC_USER using APEX admin password"
    [ -n "$APEX_LISTENER_PASSWORD" ] && echo -e "${GREEN}✓${NC} APEX_LISTENER password configured" || echo -e "${YELLOW}→${NC} APEX_LISTENER using APEX admin password"
    [ -n "$APEX_REST_PUBLIC_USER_PASSWORD" ] && echo -e "${GREEN}✓${NC} APEX_REST_PUBLIC_USER password configured" || echo -e "${YELLOW}→${NC} APEX_REST_PUBLIC_USER using APEX admin password"

    # Create podman secrets
    create_all_podman_secrets

elif [ "$SECRET_PROVIDER" == "infisical" ] || [ "$SECRET_PROVIDER" == "infisical-selfhosted" ]; then
    log_entry "INFO" "Infisical Secrets Manager mode"
    echo ""
    echo -e "${BOLD}Infisical Configuration${NC}"
    echo ""

    # Check if infisical is installed
    if ! command -v infisical &> /dev/null; then
        log_entry "INFO" "Installing Infisical CLI"
        echo -e "${YELLOW}Infisical CLI is not installed. Installing...${NC}"
        ./src/scripts/setup/setup-infisical.sh
    fi

    read -r -s -p "Infisical Token: " INFISICAL_TOKEN
    echo ""
    read -r -p "Infisical Project ID: " INFISICAL_PROJECT_ID
    log_entry "INFO" "Infisical Project ID: ${INFISICAL_PROJECT_ID}"
    read -r -p "Environment [dev]: " INFISICAL_ENVIRONMENT
    INFISICAL_ENVIRONMENT="${INFISICAL_ENVIRONMENT:-dev}"
    log_entry "INFO" "Infisical environment: ${INFISICAL_ENVIRONMENT}"

    if [ "$SECRET_PROVIDER" == "infisical-selfhosted" ]; then
        read -r -p "Infisical Server URL: " INFISICAL_API_URL
        log_entry "INFO" "Infisical self-hosted URL: ${INFISICAL_API_URL}"
        export INFISICAL_API_URL
    fi

    export INFISICAL_TOKEN
    export INFISICAL_PROJECT_ID
    export INFISICAL_ENVIRONMENT

    echo ""
    echo "Fetching secrets from Infisical..."
    log_entry "INFO" "Fetching secrets from Infisical..."
    DB_PASSWORD=$(infisical secrets get oracle_db_password --plain 2>/dev/null || infisical secrets get ORACLE_DB_PASSWORD --plain 2>/dev/null)
    APEX_PASSWORD=$(infisical secrets get oracle_apex_admin_password --plain 2>/dev/null || infisical secrets get ORACLE_APEX_ADMIN_PASSWORD --plain 2>/dev/null)

    if [ -z "$DB_PASSWORD" ] || [ -z "$APEX_PASSWORD" ]; then
        log_entry "ERROR" "Failed to fetch secrets from Infisical"
        echo -e "${RED}Error: Failed to fetch secrets!${NC}"
        echo "Please verify these secrets exist: oracle_db_password, oracle_apex_admin_password"
        exit 1
    fi

    set_env_var "ENV_DB_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_DB_DEFAULT_PASSWORD" "$DB_PASSWORD"
    set_env_var "ENV_APEX_ADMIN_PASSWORD" "$APEX_PASSWORD"

    log_entry "INFO" "Secrets fetched from Infisical successfully"
    echo -e "${GREEN}✓${NC} Secrets fetched and configured"

    # Set defaults for other passwords (Infisical basic mode)
    APEX_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
    APEX_LISTENER_PASSWORD="$APEX_PASSWORD"
    APEX_REST_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
    DEV_PASSWORD="$DB_PASSWORD"
    WORKSPACE_PASSWORD="$DB_PASSWORD"
    LIB_PASSWORD="$DB_PASSWORD"
    LIB_LOG_PASSWORD="$DB_PASSWORD"

    # Create podman secrets
    create_all_podman_secrets

else
    log_entry "INFO" "Using passwords from .env file"
    echo ""
    echo -e "${BOLD}Checking passwords from .env file${NC}"
    # shellcheck disable=SC1091
    source .env
    if [ -z "$ENV_DB_PASSWORD" ] || [ -z "$ENV_APEX_ADMIN_PASSWORD" ]; then
        log_entry "ERROR" "Passwords not configured in .env file"
        echo -e "${RED}Error: Passwords are not configured in .env file!${NC}"
        exit 1
    fi
    log_entry "INFO" "Passwords found in .env file"
    echo -e "${GREEN}✓${NC} Passwords found in .env file"
fi

# Update ORDS mode and Tomcat version in .env
set_env_var "ENV_ORDS_DEPLOYMENT_MODE" "$ORDS_MODE"
set_env_var "ENV_SECRETS_PROVIDER" "$SECRET_PROVIDER"
set_env_var "ENV_TOMCAT_VERSION" "$TOMCAT_VERSION"

# Save base image selection to .env
set_env_var "ENV_OL_VERSION" "$OL_VERSION"
set_env_var "ENV_JAVA_VERSION" "$JAVA_VERSION"
set_env_var "ENV_DOCKERFILE" "$DOCKERFILE"

# Save database source and version selection to .env
set_env_var "ENV_DB_SOURCE" "$DB_SOURCE"
set_env_var "ENV_DB_VERSION" "$DB_VERSION"
set_env_var "ENV_DB_IMAGE" "$DB_IMAGE"

# Update SID and PDB based on database version
set_env_var "ENV_DB_SID" "$DB_SID"
set_env_var "ENV_DB_SERVICE" "$DB_PDB"

# Note: Oracle password is stored in podman secrets, not in .env file
# All images use encrypted secrets: oracle_pwd (encrypted) + oracle_pwd_privkey (RSA key)
# GitHub/project-built images have a wrapper layer that decrypts at startup

################################################################################
# Step 8: Clean and Build Containers
################################################################################
log_entry "INFO" "STEP 8: Clean and Build Containers"
log_entry "INFO" "Configuration summary:"
log_entry "INFO" "  Oracle Linux: ${OL_VERSION}"
log_entry "INFO" "  Java Version: ${JAVA_VERSION}"
log_entry "INFO" "  Database source: ${DB_SOURCE}"
log_entry "INFO" "  Database: Oracle ${DB_VERSION} (${DB_IMAGE})"
log_entry "INFO" "  ORDS mode: ${ORDS_MODE}"
log_entry "INFO" "  Reverse proxy: ${PROXY_TYPE}"
log_entry "INFO" "  Secret provider: ${SECRET_PROVIDER}"
echo ""
echo -e "${BLUE}[7/10]${NC} ${BOLD}Cleaning and Building Containers${NC}"
echo ""

# Stop and remove existing containers and volumes
log_entry "INFO" "Stopping existing containers..."
echo "Stopping existing containers..."
podman-compose down -v 2>/dev/null || true

# Clean volumes if --clean flag was provided
if [ "$CLEAN_VOLUMES" = true ]; then
    log_entry "INFO" "Removing Oracle data volumes (--clean flag)..."
    echo -e "${YELLOW}Removing Oracle data volumes for fresh install...${NC}"
    podman volume rm apex_oracle_vol 2>/dev/null || true
    podman volume rm apex_logs_vol 2>/dev/null || true
    echo -e "${GREEN}✓${NC} Volumes removed"
fi

# Remove old images to force fresh build
log_entry "INFO" "Removing old images..."
echo "Removing old images..."
podman rmi -f apex-oracle-server:latest 2>/dev/null || true
podman rmi -f baw-builder:latest 2>/dev/null || true
podman rmi -f localhost/apex-oracle-server:latest 2>/dev/null || true
podman rmi -f localhost/baw-builder:latest 2>/dev/null || true

# Build database image from source if requested
if [ "$BUILD_DB_FROM_GITHUB" = "true" ]; then
    echo ""
    echo -e "${CYAN}⏳${NC} Building Oracle Database from official GitHub sources..."
    log_entry "INFO" "Building database from Oracle GitHub Dockerfiles"

    if [ -f "$SCRIPT_DIR/src/scripts/setup/build-oracle-official.sh" ]; then
        bash "$SCRIPT_DIR/src/scripts/setup/build-oracle-official.sh" \
            --version "$DB_VERSION" \
            --tag "$DB_IMAGE" \
            --no-cache

        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓${NC} Oracle Database image built from GitHub sources"
            log_entry "INFO" "Database image built successfully: $DB_IMAGE"
        else
            echo -e "${RED}✗${NC} Failed to build Oracle Database image"
            log_entry "ERROR" "Failed to build database image from GitHub"
            exit 1
        fi
    else
        echo -e "${RED}✗${NC} Build script not found: src/scripts/setup/build-oracle-official.sh"
        log_entry "ERROR" "Build script not found"
        exit 1
    fi
fi

if [ "$BUILD_DB_FROM_PROJECT" = "true" ]; then
    echo ""
    echo -e "${YELLOW}⚠${NC} Project database Dockerfiles are deprecated"
    echo "  Using Oracle Container Registry image instead"
    log_entry "WARN" "Project database Dockerfiles deprecated, using registry image"
    DB_IMAGE="container-registry.oracle.com/database/free:latest"
fi

echo ""
log_entry "INFO" "Building ORDS/APEX server container with Oracle Linux ${OL_VERSION}..."
echo "Building ORDS/APEX server container with Oracle Linux ${OL_VERSION}, Java ${JAVA_VERSION}..."
echo "(this may take several minutes)"
echo ""

podman-compose -f docker-compose.yml build --no-cache 2>&1 | while read -r line; do
    if [[ "$line" == *"STEP"* ]] || [[ "$line" == *"Successfully"* ]] || [[ "$line" == *"--->"* ]]; then
        echo "$line"
    fi
done

log_entry "INFO" "Containers built successfully"
echo ""
echo -e "${GREEN}✓${NC} Containers built"

################################################################################
# Step 9: Start Containers
################################################################################
log_entry "INFO" "STEP 9: Starting Containers"
echo ""
echo -e "${BLUE}[8/10]${NC} ${BOLD}Starting Containers${NC}"
echo ""

# Oracle Database container uses encrypted secrets (oracle_pwd, oracle_pwd_privkey)
# which were created by create_oracle_encrypted_secrets() earlier
log_entry "INFO" "Starting containers with Oracle encrypted secrets..."

# Start containers with selected proxy
case $PROXY_TYPE in
    traefik)
        log_entry "INFO" "Starting containers with Traefik proxy..."
        podman-compose up -d
        ;;
    caddy)
        log_entry "INFO" "Starting containers with Caddy proxy..."
        podman-compose -f docker-compose.yml -f docker-compose.caddy.yml up -d
        ;;
    npm)
        log_entry "INFO" "Starting containers with Nginx Proxy Manager..."
        podman-compose -f docker-compose.yml -f docker-compose.npm.yml up -d
        ;;
esac

echo ""
log_entry "INFO" "Waiting for database to start..."
echo "Waiting for database to start..."

# Wait for database to be healthy
for _ in {1..60}; do
    if podman exec apex-oracle-database /opt/oracle/checkDBStatus.sh &>/dev/null; then
        log_entry "INFO" "Database started successfully"
        echo -e "${GREEN}✓${NC} Database started"
        break
    fi
    echo -n "."
    sleep 5
done

################################################################################
# Step 10: Install APEX in Database Container
################################################################################
log_entry "INFO" "STEP 10: Installing APEX in Database Container"
echo ""
echo -e "${BLUE}[9/10]${NC} ${BOLD}Installing APEX in Database Container${NC}"
echo ""
echo -e "☕ Grab a cup of coffee and relax..."
echo -e "   Downloading and installing Oracle APEX (this takes 5-10 minutes)... 🚀"
echo ""

# Copy APEX install script to database container and run it
APEX_DB_SCRIPT="./src/scripts/oracle/apex/install-db.sh"
if [ -f "$APEX_DB_SCRIPT" ]; then
    log_entry "INFO" "Copying APEX install script to database container"
    # Copy script to database container
    podman cp "$APEX_DB_SCRIPT" apex-oracle-database:/tmp/install-apex-db.sh

    # Run APEX installation from database container
    log_entry "INFO" "Running APEX database installation..."
    if podman exec apex-oracle-database bash /tmp/install-apex-db.sh 2>&1 | tee /tmp/apex-db-install.log; then
        log_entry "INFO" "APEX database installation completed successfully"
        echo ""
        echo -e "${GREEN}✓${NC} APEX database installation completed"
    else
        log_entry "ERROR" "APEX database installation failed"
        echo ""
        echo -e "${RED}APEX database installation failed!${NC}"
        echo "Check logs: /tmp/apex-db-install.log"
        exit 1
    fi
else
    log_entry "WARN" "APEX database install script not found at ${APEX_DB_SCRIPT}"
    echo -e "${YELLOW}Warning: APEX database install script not found at $APEX_DB_SCRIPT${NC}"
    echo "Falling back to server container installation..."

    # Wait for server container to install APEX (legacy mode)
    podman logs -f apex-oracle-server 2>&1 &
    LOG_PID=$!

    for _ in {1..180}; do
        if podman logs apex-oracle-server 2>&1 | grep -q "ORDS Deployment Mode:\|Installation Complete\|APEX Access URLs"; then
            log_entry "INFO" "APEX installation completed (legacy mode)"
            echo ""
            echo -e "${GREEN}✓${NC} APEX installation completed"
            kill $LOG_PID 2>/dev/null
            break
        fi
        if podman logs apex-oracle-server 2>&1 | grep -q "FATAL\|installation failed"; then
            log_entry "ERROR" "APEX installation failed (legacy mode)"
            echo ""
            echo -e "${RED}An error occurred during installation!${NC}"
            kill $LOG_PID 2>/dev/null
            break
        fi
        sleep 5
    done
    kill $LOG_PID 2>/dev/null
fi

################################################################################
# Step 11: Start ORDS in Server Container
################################################################################
log_entry "INFO" "STEP 11: Starting ORDS in Server Container"
echo ""
echo -e "${BLUE}[10/10]${NC} ${BOLD}Starting ORDS in Server Container${NC}"
echo ""
echo "Installing and starting ORDS..."

# Copy and run ORDS setup in server container
ORDS_SCRIPT="./src/scripts/oracle/apex/install-ords.sh"
if [ -f "$ORDS_SCRIPT" ]; then
    log_entry "INFO" "Copying ORDS install script to server container"
    podman cp "$ORDS_SCRIPT" apex-oracle-server:/tmp/install-ords.sh
fi

log_entry "INFO" "Running ORDS installation..."
if podman exec apex-oracle-server bash -c '/tmp/install-ords.sh' 2>&1 | tee /tmp/ords-install.log; then
    log_entry "INFO" "ORDS installation completed successfully"
    echo ""
    echo -e "${GREEN}✓${NC} ORDS installation completed"
else
    log_entry "WARN" "ORDS installation had warnings"
    echo ""
    echo -e "${YELLOW}!${NC} ORDS installation had warnings (check logs)"
fi

################################################################################
# Complete!
################################################################################
echo ""
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║                    Installation Complete!                        ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${GREEN}APEX Access (Trusted HTTPS via ${PROXY_TYPE^}):${NC}"
echo "  https://localhost/ords/apex       (no browser warning!)"
echo "  https://apex.localhost/ords/apex  (alternative)"
echo ""
echo -e "${GREEN}APEX Admin:${NC}"
echo "  URL:      https://localhost/ords/apex_admin"
echo "  Username: ADMIN"
echo ""

case $PROXY_TYPE in
    traefik)
        echo -e "${GREEN}Traefik Dashboard:${NC}"
        echo "  URL:      http://localhost:8080/dashboard/"
        echo "  Auth:     admin / admin (change in dynamic.yml)"
        echo ""
        ;;
    caddy)
        echo -e "${CYAN}Note:${NC} Caddy provides trusted certificates - no browser warnings!"
        echo ""
        ;;
    npm)
        echo -e "${GREEN}Nginx Proxy Manager Admin:${NC}"
        echo "  URL:      http://localhost:81"
        echo "  Login:    admin@example.com / changeme (first login)"
        echo -e "${YELLOW}Note:${NC} Configure proxy host for apex-oracle-server:9443"
        echo ""
        ;;
esac

echo -e "${YELLOW}Direct access (self-signed, bypass proxy):${NC}"
echo "  https://localhost:9443/ords/apex"
echo ""
if [ -n "$DEV_WORKSPACE" ]; then
    echo -e "${GREEN}Developer Workspace:${NC}"
    echo "  Workspace: $DEV_WORKSPACE"
    echo "  Username:  $DEV_USERNAME"
    echo "  Email:     $DEV_EMAIL"
    echo ""
fi
echo -e "${GREEN}Useful Commands:${NC}"
echo "  podman logs -f apex-oracle-server    # Follow logs"
echo "  podman exec -it apex-oracle-server bash  # Enter container"
echo "  podman-compose down                  # Stop"
echo "  podman-compose up -d                 # Start"
echo ""

################################################################################
# Log completion
################################################################################
log_entry "INFO" "Installation completed successfully"
log_entry "INFO" "Total installation time: $SECONDS seconds"

# Write log footer
{
    echo ""
    echo "================================================================================"
    echo "Installation completed: $(date '+%Y-%m-%d %H:%M:%S')"
    echo "Total duration: $SECONDS seconds"
    echo "================================================================================"
}

# Filter errors from the main log file to create error log
echo "Filtering errors from log..."
filter_errors_from_log

# Show log file locations
echo -e "${CYAN}Log files:${NC}"
echo "  Full log:   ${LOG_FILE}"
echo "  Error log:  ${ERROR_LOG_FILE}"
echo ""

# Check if there were any errors
if [ -s "$ERROR_LOG_FILE" ]; then
    ERROR_COUNT=$(wc -l < "$ERROR_LOG_FILE")
    echo -e "${YELLOW}Note:${NC} ${ERROR_COUNT} warning/error lines were logged. Check: ${ERROR_LOG_FILE}"
    echo ""
fi
