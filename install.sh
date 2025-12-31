#!/bin/bash
################################################################################
# Oracle APEX Development Environment - Easy Installer
# Simple installer: choose options and everything happens automatically
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# Create log directory if it doesn't exist
mkdir -p "$SCRIPT_DIR/log"

# Installation log file with timestamp
INSTALL_LOG="$SCRIPT_DIR/log/install_$(date '+%Y%m%d_%H%M%S').log"
echo "================================================================================" > "$INSTALL_LOG"
echo "Oracle APEX Development Environment - Installation Log" >> "$INSTALL_LOG"
echo "Started: $(date '+%Y-%m-%d %H:%M:%S')" >> "$INSTALL_LOG"
echo "================================================================================" >> "$INSTALL_LOG"
echo "" >> "$INSTALL_LOG"

# Function to mask passwords in log output
mask_password() {
    local text="$1"
    # Mask any value that looks like a password (after = sign)
    # Also mask tokens and access keys
    echo "$text" | sed -E \
        -e 's/(PASSWORD|password|Password|PASSWD|passwd)=.*/\1=********/g' \
        -e 's/(TOKEN|token|Token|ACCESS_TOKEN|access_token)=.*/\1=********/g' \
        -e 's/(SECRET|secret|Secret|API_KEY|api_key)=.*/\1=********/g' \
        -e 's/Arm62486[^[:space:]]*/********/g'
}

# Logging function - logs to both console and file
log() {
    local msg="$1"
    local masked_msg=$(mask_password "$msg")
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $masked_msg" >> "$INSTALL_LOG"
}

# Log command output to file only
log_cmd() {
    local label="$1"
    echo "" >> "$INSTALL_LOG"
    echo "======== $label ========" >> "$INSTALL_LOG"
    # Read from stdin and log each line, masking passwords
    while IFS= read -r line; do
        echo "$line"  # Output to console
        mask_password "$line" >> "$INSTALL_LOG"  # Log masked version
    done
    echo "======== end $label ========" >> "$INSTALL_LOG"
    echo "" >> "$INSTALL_LOG"
}

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log "Installation started"
log "Script directory: $SCRIPT_DIR"
log "Log file: $INSTALL_LOG"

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

log "STEP 1: Base Image Selection"
while true; do
    read -p "Selection [1-3]: " BASE_IMAGE_CHOICE
    case $BASE_IMAGE_CHOICE in
        1) BASE_IMAGE="oraclelinux8"; DOCKERFILE="Dockerfile.oraclelinux8"; break ;;
        2) BASE_IMAGE="oraclelinux9"; DOCKERFILE="Dockerfile.oraclelinux9"; break ;;
        3) BASE_IMAGE="oraclelinux10"; DOCKERFILE="Dockerfile.oraclelinux10"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-3.${NC}" ;;
    esac
done

log "Selected base image: $BASE_IMAGE (Dockerfile: $DOCKERFILE)"
echo ""
echo -e "${GREEN}✓${NC} Selected base image: $BASE_IMAGE"

################################################################################
# Step 2: Database Version Selection
################################################################################
echo ""
echo -e "${BLUE}[2/6]${NC} ${BOLD}Database Version Selection${NC}"
echo ""
echo "Which Oracle Database version would you like to use?"
echo ""
echo -e "  ${CYAN}1)${NC} Oracle 19c - long-term support, most compatible"
echo -e "  ${CYAN}2)${NC} Oracle 21c - innovation release"
echo -e "  ${CYAN}3)${NC} Oracle 23ai - AI features, recommended"
echo -e "  ${CYAN}4)${NC} Oracle 26ai - latest, cutting-edge"
echo ""

log "STEP 2: Database Version Selection"
while true; do
    read -p "Selection [1-4]: " DB_VERSION_CHOICE
    case $DB_VERSION_CHOICE in
        1) DB_VERSION="19c"; DB_IMAGE="container-registry.oracle.com/database/enterprise:19.3.0.0"; DB_SID="ORCLCDB"; DB_PDB="ORCLPDB1"; break ;;
        2) DB_VERSION="21c"; DB_IMAGE="container-registry.oracle.com/database/express:21.3.0-xe"; DB_SID="XE"; DB_PDB="XEPDB1"; break ;;
        3) DB_VERSION="23ai"; DB_IMAGE="container-registry.oracle.com/database/free:23.6.0.24.10"; DB_SID="FREE"; DB_PDB="FREEPDB1"; break ;;
        4) DB_VERSION="26ai"; DB_IMAGE="container-registry.oracle.com/database/free:latest"; DB_SID="FREE"; DB_PDB="FREEPDB1"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-4.${NC}" ;;
    esac
done

log "Selected database: Oracle $DB_VERSION (Image: $DB_IMAGE, SID: $DB_SID, PDB: $DB_PDB)"
echo ""
echo -e "${GREEN}✓${NC} Selected database: Oracle $DB_VERSION"

################################################################################
# Step 3: Secret Provider Selection
################################################################################
echo ""
echo -e "${BLUE}[3/6]${NC} ${BOLD}Password Management Selection${NC}"
echo ""
echo "How would you like to provide passwords?"
echo ""
echo -e "  ${CYAN}1)${NC} Interactive entry (type now)"
echo -e "  ${CYAN}2)${NC} Bitwarden Secrets Manager (cloud)"
echo -e "  ${CYAN}3)${NC} Bitwarden Secrets Manager (self-hosted)"
echo -e "  ${CYAN}4)${NC} Infisical (cloud)"
echo -e "  ${CYAN}5)${NC} Infisical (self-hosted)"
echo -e "  ${CYAN}6)${NC} From .env file (already configured)"
echo ""

log "STEP 3: Secret Provider Selection"
while true; do
    read -p "Selection [1-6]: " SECRET_CHOICE
    case $SECRET_CHOICE in
        1) SECRET_PROVIDER="manual"; break ;;
        2) SECRET_PROVIDER="bitwarden"; break ;;
        3) SECRET_PROVIDER="bitwarden-selfhosted"; break ;;
        4) SECRET_PROVIDER="infisical"; break ;;
        5) SECRET_PROVIDER="infisical-selfhosted"; break ;;
        6) SECRET_PROVIDER="env"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter a number between 1-6.${NC}" ;;
    esac
done

log "Selected secret provider: $SECRET_PROVIDER"
echo ""
echo -e "${GREEN}✓${NC} Selected provider: $SECRET_PROVIDER"

################################################################################
# Step 3: ORDS Deployment Mode
################################################################################
echo ""
echo -e "${BLUE}[4/6]${NC} ${BOLD}ORDS Deployment Mode${NC}"
echo ""
echo "Which mode would you like to use?"
echo ""
echo -e "  ${CYAN}1)${NC} Standalone ORDS (Jetty) - simpler, recommended"
echo -e "  ${CYAN}2)${NC} Tomcat - if you have Tomcat experience"
echo ""

log "STEP 4: ORDS Deployment Mode Selection"
while true; do
    read -p "Selection [1-2]: " ORDS_CHOICE
    case $ORDS_CHOICE in
        1) ORDS_MODE="standalone"; break ;;
        2) ORDS_MODE="tomcat"; break ;;
        *) echo -e "${RED}Invalid selection. Please enter 1 or 2.${NC}" ;;
    esac
done

log "Selected ORDS mode: $ORDS_MODE"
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
    log "Selected Tomcat version: $TOMCAT_VERSION (forced for ORDS compatibility)"
    echo -e "${GREEN}✓${NC} Tomcat version: $TOMCAT_VERSION (forced for ORDS compatibility)"
else
    TOMCAT_VERSION="${ENV_TOMCAT_VERSION:-9.0.113}"
    log "ORDS standalone mode (Jetty), Tomcat version: $TOMCAT_VERSION"
fi

################################################################################
# Step 5: Collect Secrets (if manual)
################################################################################
log "STEP 5: Secrets/Password Collection"
if [ "$SECRET_PROVIDER" == "manual" ]; then
    log "Manual password entry mode"
    echo ""
    echo -e "${BOLD}Password Entry${NC}"
    echo ""
    echo "Oracle password requirements:"
    echo "  - Minimum 12 characters"
    echo "  - At least 1 uppercase letter (A-Z)"
    echo "  - At least 1 lowercase letter (a-z)"
    echo "  - At least 1 number (0-9)"
    echo "  - At least 1 special character (!@#\$%^&*()_+=-)"
    echo ""

    # Database password
    while true; do
        read -s -p "Oracle Database SYS password: " DB_PASSWORD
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
        if ! echo "$DB_PASSWORD" | grep -q '[!@#$%^&*()_+=-]'; then
            echo -e "${RED}Error: At least 1 special character required${NC}"
            continue
        fi

        read -s -p "Confirm password: " DB_PASSWORD_CONFIRM
        echo ""

        if [ "$DB_PASSWORD" != "$DB_PASSWORD_CONFIRM" ]; then
            echo -e "${RED}Passwords do not match!${NC}"
            continue
        fi

        break
    done
    log "Database password set (masked)"
    echo -e "${GREEN}✓${NC} Database password set"

    # APEX Admin password
    echo ""
    while true; do
        read -s -p "APEX Admin password: " APEX_PASSWORD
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
        if ! echo "$APEX_PASSWORD" | grep -q '[!@#$%^&*()_+=-]'; then
            echo -e "${RED}Error: At least 1 special character required${NC}"
            continue
        fi

        read -s -p "Confirm password: " APEX_PASSWORD_CONFIRM
        echo ""

        if [ "$APEX_PASSWORD" != "$APEX_PASSWORD_CONFIRM" ]; then
            echo -e "${RED}Passwords do not match!${NC}"
            continue
        fi

        break
    done
    log "APEX Admin password set (masked)"
    echo -e "${GREEN}✓${NC} APEX Admin password set"

    # APEX Admin Email
    echo ""
    read -p "APEX Admin email [admin@localhost]: " APEX_ADMIN_EMAIL
    APEX_ADMIN_EMAIL="${APEX_ADMIN_EMAIL:-admin@localhost}"
    log "APEX Admin email: $APEX_ADMIN_EMAIL"
    echo -e "${GREEN}✓${NC} Admin email: $APEX_ADMIN_EMAIL"

    # APEX REST User Passwords (optional - advanced)
    echo ""
    echo -e "${BOLD}APEX REST User Passwords (optional - press Enter to use APEX Admin password)${NC}"
    echo ""

    # APEX_PUBLIC_USER password
    read -s -p "APEX_PUBLIC_USER password [same as APEX Admin]: " APEX_PUBLIC_USER_PASSWORD
    echo ""
    if [ -z "$APEX_PUBLIC_USER_PASSWORD" ]; then
        APEX_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
        log "APEX_PUBLIC_USER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log "APEX_PUBLIC_USER password: custom password set (masked)"
        echo -e "${GREEN}✓${NC} APEX_PUBLIC_USER password set"
    fi

    # APEX_LISTENER password
    read -s -p "APEX_LISTENER password [same as APEX Admin]: " APEX_LISTENER_PASSWORD
    echo ""
    if [ -z "$APEX_LISTENER_PASSWORD" ]; then
        APEX_LISTENER_PASSWORD="$APEX_PASSWORD"
        log "APEX_LISTENER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log "APEX_LISTENER password: custom password set (masked)"
        echo -e "${GREEN}✓${NC} APEX_LISTENER password set"
    fi

    # APEX_REST_PUBLIC_USER password
    read -s -p "APEX_REST_PUBLIC_USER password [same as APEX Admin]: " APEX_REST_PUBLIC_USER_PASSWORD
    echo ""
    if [ -z "$APEX_REST_PUBLIC_USER_PASSWORD" ]; then
        APEX_REST_PUBLIC_USER_PASSWORD="$APEX_PASSWORD"
        log "APEX_REST_PUBLIC_USER password: using APEX Admin password"
        echo -e "${CYAN}  Using APEX Admin password${NC}"
    else
        log "APEX_REST_PUBLIC_USER password: custom password set (masked)"
        echo -e "${GREEN}✓${NC} APEX_REST_PUBLIC_USER password set"
    fi

    # Developer Workspace (optional)
    echo ""
    echo -e "${BOLD}Developer Workspace Setup (optional)${NC}"
    read -p "Create developer workspace? [Y/n]: " CREATE_WORKSPACE
    CREATE_WORKSPACE="${CREATE_WORKSPACE:-Y}"

    if [[ "$CREATE_WORKSPACE" =~ ^[Yy]$ ]]; then
        log "Developer workspace: creating"
        read -p "Workspace name [DEV_WORKSPACE]: " DEV_WORKSPACE
        DEV_WORKSPACE="${DEV_WORKSPACE:-DEV_WORKSPACE}"
        log "Developer workspace name: $DEV_WORKSPACE"

        read -p "Developer username [DEVELOPER]: " DEV_USERNAME
        DEV_USERNAME="${DEV_USERNAME:-DEVELOPER}"
        log "Developer username: $DEV_USERNAME"

        read -p "Developer email: " DEV_EMAIL
        while [ -z "$DEV_EMAIL" ]; do
            echo -e "${RED}Email is required${NC}"
            read -p "Developer email: " DEV_EMAIL
        done
        log "Developer email: $DEV_EMAIL"

        echo ""
        echo "Developer password (same requirements as before):"
        while true; do
            read -s -p "Developer password: " DEV_PASSWORD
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
            if ! echo "$DEV_PASSWORD" | grep -q '[!@#$%^&*()_+=-]'; then
                echo -e "${RED}Error: At least 1 special character required${NC}"
                continue
            fi

            read -s -p "Confirm password: " DEV_PASSWORD_CONFIRM
            echo ""

            if [ "$DEV_PASSWORD" != "$DEV_PASSWORD_CONFIRM" ]; then
                echo -e "${RED}Passwords do not match!${NC}"
                continue
            fi

            break
        done
        log "Developer password set (masked)"
        log "Developer workspace configured: $DEV_WORKSPACE / $DEV_USERNAME"
        echo -e "${GREEN}✓${NC} Developer workspace configured"

        # Save developer settings to .env
        sed -i "s/^ENV_APEX_DEFAULT_WORKSPACE=.*/ENV_APEX_DEFAULT_WORKSPACE=$DEV_WORKSPACE/" .env

        # Add developer settings if not exist
        if ! grep -q "ENV_DEV_USERNAME" .env; then
            echo "" >> .env
            echo "# Developer Workspace Settings" >> .env
            echo "ENV_DEV_WORKSPACE=$DEV_WORKSPACE" >> .env
            echo "ENV_DEV_USERNAME=$DEV_USERNAME" >> .env
            echo "ENV_DEV_EMAIL=$DEV_EMAIL" >> .env
            echo "ENV_DEV_PASSWORD=$DEV_PASSWORD" >> .env
        else
            sed -i "s/^ENV_DEV_WORKSPACE=.*/ENV_DEV_WORKSPACE=$DEV_WORKSPACE/" .env
            sed -i "s/^ENV_DEV_USERNAME=.*/ENV_DEV_USERNAME=$DEV_USERNAME/" .env
            sed -i "s/^ENV_DEV_EMAIL=.*/ENV_DEV_EMAIL=$DEV_EMAIL/" .env
            sed -i "s/^ENV_DEV_PASSWORD=.*/ENV_DEV_PASSWORD=$DEV_PASSWORD/" .env
        fi
    fi

    # Custom Schema Configuration (for BAW PL/SQL packages)
    echo ""
    echo -e "${BOLD}Custom Schema Configuration (optional)${NC}"
    echo ""
    echo "The custom schema installation requires additional configuration."
    echo "These settings are used for the LIB and LIB_LOG schemas."
    echo ""
    read -p "Install custom schema (BAW packages)? [Y/n]: " INSTALL_CUSTOM_SCHEMA
    INSTALL_CUSTOM_SCHEMA="${INSTALL_CUSTOM_SCHEMA:-Y}"

    if [[ "$INSTALL_CUSTOM_SCHEMA" =~ ^[Yy]$ ]]; then
        log "Custom schema installation: enabled"
        # Workspace schema name
        echo ""
        read -p "Workspace schema name [DEV_WORKSPACE]: " BAW_WORKSPACE_SCHEMA
        BAW_WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-DEV_WORKSPACE}"
        log "BAW workspace schema: $BAW_WORKSPACE_SCHEMA"
        echo -e "${GREEN}✓${NC} Workspace schema: $BAW_WORKSPACE_SCHEMA"

        # Workspace schema password (APEX creates this schema with this password)
        echo ""
        echo "Workspace schema password (press Enter to use Database password):"
        echo "(This is the password for the $BAW_WORKSPACE_SCHEMA Oracle user)"
        read -s -p "Workspace password: " BAW_WORKSPACE_PASSWORD
        echo ""
        if [ -z "$BAW_WORKSPACE_PASSWORD" ]; then
            BAW_WORKSPACE_PASSWORD="$DB_PASSWORD"
            log "BAW workspace password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log "BAW workspace password: custom password set (masked)"
            echo -e "${GREEN}✓${NC} Workspace password set"
        fi

        # LIB schema password
        echo ""
        echo "LIB schema password (press Enter to use Database password):"
        read -s -p "LIB password: " BAW_LIB_PASSWORD
        echo ""
        if [ -z "$BAW_LIB_PASSWORD" ]; then
            BAW_LIB_PASSWORD="$DB_PASSWORD"
            log "BAW LIB password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log "BAW LIB password: custom password set (masked)"
            echo -e "${GREEN}✓${NC} LIB password set"
        fi

        # LIB_LOG schema password
        echo ""
        echo "LIB_LOG schema password (press Enter to use Database password):"
        read -s -p "LIB_LOG password: " BAW_LIB_LOG_PASSWORD
        echo ""
        if [ -z "$BAW_LIB_LOG_PASSWORD" ]; then
            BAW_LIB_LOG_PASSWORD="$DB_PASSWORD"
            log "BAW LIB_LOG password: using Database password"
            echo -e "${CYAN}  Using Database password${NC}"
        else
            log "BAW LIB_LOG password: custom password set (masked)"
            echo -e "${GREEN}✓${NC} LIB_LOG password set"
        fi

        # Container name is the PDB name (already selected)
        BAW_CONTAINER_NAME="$DB_PDB"
        log "BAW container/PDB name: $BAW_CONTAINER_NAME"
        log "Custom schema configuration complete"
        echo ""
        echo -e "${GREEN}✓${NC} Container/PDB name: $BAW_CONTAINER_NAME"
        echo -e "${GREEN}✓${NC} Custom schema configuration complete"

        # Save custom schema settings to .env
        if ! grep -q "ENV_INSTALL_CUSTOM_SCHEMA=" .env; then
            echo "" >> .env
            echo "# Custom Schema Settings (BAW)" >> .env
        fi

        # Update or add custom schema settings
        if grep -q "^ENV_INSTALL_CUSTOM_SCHEMA=" .env 2>/dev/null; then
            sed -i "s/^ENV_INSTALL_CUSTOM_SCHEMA=.*/ENV_INSTALL_CUSTOM_SCHEMA=true/" .env
        else
            echo "ENV_INSTALL_CUSTOM_SCHEMA=true" >> .env
        fi

        if grep -q "^ENV_BAW_WORKSPACE_SCHEMA=" .env 2>/dev/null; then
            sed -i "s/^ENV_BAW_WORKSPACE_SCHEMA=.*/ENV_BAW_WORKSPACE_SCHEMA=$BAW_WORKSPACE_SCHEMA/" .env
        else
            echo "ENV_BAW_WORKSPACE_SCHEMA=$BAW_WORKSPACE_SCHEMA" >> .env
        fi

        if grep -q "^ENV_BAW_WORKSPACE_PASSWORD=" .env 2>/dev/null; then
            sed -i "s/^ENV_BAW_WORKSPACE_PASSWORD=.*/ENV_BAW_WORKSPACE_PASSWORD=$BAW_WORKSPACE_PASSWORD/" .env
        else
            echo "ENV_BAW_WORKSPACE_PASSWORD=$BAW_WORKSPACE_PASSWORD" >> .env
        fi

        if grep -q "^ENV_BAW_LIB_PASSWORD=" .env 2>/dev/null; then
            sed -i "s/^ENV_BAW_LIB_PASSWORD=.*/ENV_BAW_LIB_PASSWORD=$BAW_LIB_PASSWORD/" .env
        else
            echo "ENV_BAW_LIB_PASSWORD=$BAW_LIB_PASSWORD" >> .env
        fi

        if grep -q "^ENV_BAW_LIB_LOG_PASSWORD=" .env 2>/dev/null; then
            sed -i "s/^ENV_BAW_LIB_LOG_PASSWORD=.*/ENV_BAW_LIB_LOG_PASSWORD=$BAW_LIB_LOG_PASSWORD/" .env
        else
            echo "ENV_BAW_LIB_LOG_PASSWORD=$BAW_LIB_LOG_PASSWORD" >> .env
        fi

        if grep -q "^ENV_BAW_CONTAINER_NAME=" .env 2>/dev/null; then
            sed -i "s/^ENV_BAW_CONTAINER_NAME=.*/ENV_BAW_CONTAINER_NAME=$BAW_CONTAINER_NAME/" .env
        else
            echo "ENV_BAW_CONTAINER_NAME=$BAW_CONTAINER_NAME" >> .env
        fi
    else
        # Disable custom schema installation
        log "Custom schema installation: disabled"
        if grep -q "^ENV_INSTALL_CUSTOM_SCHEMA=" .env 2>/dev/null; then
            sed -i "s/^ENV_INSTALL_CUSTOM_SCHEMA=.*/ENV_INSTALL_CUSTOM_SCHEMA=false/" .env
        fi
        echo -e "${CYAN}  Custom schema installation skipped${NC}"
    fi

    # Update .env with passwords
    log "Updating .env file with collected configuration..."
    sed -i "s/^ENV_DB_PASSWORD=.*/ENV_DB_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_DB_DEFAULT_PASSWORD=.*/ENV_DB_DEFAULT_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_APEX_ADMIN_PASSWORD=.*/ENV_APEX_ADMIN_PASSWORD=$APEX_PASSWORD/" .env
    sed -i "s/^ENV_APEX_ADMIN_EMAIL=.*/ENV_APEX_ADMIN_EMAIL=$APEX_ADMIN_EMAIL/" .env
    sed -i "s/^ENV_APEX_EMAIL=.*/ENV_APEX_EMAIL=$APEX_ADMIN_EMAIL/" .env

    # Update APEX REST user passwords
    sed -i "s/^ENV_APEX_PUBLIC_USER_PASSWORD=.*/ENV_APEX_PUBLIC_USER_PASSWORD=$APEX_PUBLIC_USER_PASSWORD/" .env
    sed -i "s/^ENV_APEX_LISTENER_PASSWORD=.*/ENV_APEX_LISTENER_PASSWORD=$APEX_LISTENER_PASSWORD/" .env
    sed -i "s/^ENV_APEX_REST_PUBLIC_USER_PASSWORD=.*/ENV_APEX_REST_PUBLIC_USER_PASSWORD=$APEX_REST_PUBLIC_USER_PASSWORD/" .env
    log ".env file updated with passwords (masked in log)"

elif [ "$SECRET_PROVIDER" == "bitwarden" ] || [ "$SECRET_PROVIDER" == "bitwarden-selfhosted" ]; then
    log "Bitwarden secret provider mode"
    echo ""
    echo -e "${BOLD}Bitwarden Secrets Manager Configuration${NC}"
    echo ""

    # Check if bws is installed
    if ! command -v bws &> /dev/null; then
        log "bws CLI not found, installing..."
        echo -e "${YELLOW}bws CLI is not installed. Installing...${NC}"
        ./src/scripts/setup/setup-bitwarden.sh
    fi

    read -s -p "BWS Access Token: " BWS_ACCESS_TOKEN
    echo ""
    read -p "BWS Project ID: " BWS_PROJECT_ID
    log "BWS Project ID: $BWS_PROJECT_ID"

    if [ "$SECRET_PROVIDER" == "bitwarden-selfhosted" ]; then
        read -p "Bitwarden Server URL: " BWS_API_URL
        log "Bitwarden Server URL: $BWS_API_URL"
        export BWS_API_URL
    fi

    export BWS_ACCESS_TOKEN
    export BWS_PROJECT_ID

    echo ""
    log "Fetching secrets from Bitwarden..."
    echo "Fetching secrets from Bitwarden..."
    DB_PASSWORD=$(bws secret list 2>/dev/null | jq -r '.[] | select(.key == "oracle_db_password") | .value')
    APEX_PASSWORD=$(bws secret list 2>/dev/null | jq -r '.[] | select(.key == "oracle_apex_admin_password") | .value')

    if [ -z "$DB_PASSWORD" ] || [ -z "$APEX_PASSWORD" ]; then
        log "ERROR: Failed to fetch secrets from Bitwarden"
        echo -e "${RED}Error: Failed to fetch secrets!${NC}"
        echo "Please verify these secrets exist: oracle_db_password, oracle_apex_admin_password"
        exit 1
    fi

    sed -i "s/^ENV_DB_PASSWORD=.*/ENV_DB_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_DB_DEFAULT_PASSWORD=.*/ENV_DB_DEFAULT_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_APEX_ADMIN_PASSWORD=.*/ENV_APEX_ADMIN_PASSWORD=$APEX_PASSWORD/" .env

    log "Bitwarden secrets fetched and configured successfully"
    echo -e "${GREEN}✓${NC} Secrets fetched and configured"

elif [ "$SECRET_PROVIDER" == "infisical" ] || [ "$SECRET_PROVIDER" == "infisical-selfhosted" ]; then
    log "Infisical secret provider mode"
    echo ""
    echo -e "${BOLD}Infisical Configuration${NC}"
    echo ""

    # Check if infisical is installed
    if ! command -v infisical &> /dev/null; then
        log "Infisical CLI not found, installing..."
        echo -e "${YELLOW}Infisical CLI is not installed. Installing...${NC}"
        ./src/scripts/setup/setup-infisical.sh
    fi

    read -s -p "Infisical Token: " INFISICAL_TOKEN
    echo ""
    read -p "Infisical Project ID: " INFISICAL_PROJECT_ID
    log "Infisical Project ID: $INFISICAL_PROJECT_ID"
    read -p "Environment [dev]: " INFISICAL_ENVIRONMENT
    INFISICAL_ENVIRONMENT="${INFISICAL_ENVIRONMENT:-dev}"
    log "Infisical Environment: $INFISICAL_ENVIRONMENT"

    if [ "$SECRET_PROVIDER" == "infisical-selfhosted" ]; then
        read -p "Infisical Server URL: " INFISICAL_API_URL
        log "Infisical Server URL: $INFISICAL_API_URL"
        export INFISICAL_API_URL
    fi

    export INFISICAL_TOKEN
    export INFISICAL_PROJECT_ID
    export INFISICAL_ENVIRONMENT

    echo ""
    log "Fetching secrets from Infisical..."
    echo "Fetching secrets from Infisical..."
    DB_PASSWORD=$(infisical secrets get oracle_db_password --plain 2>/dev/null || infisical secrets get ORACLE_DB_PASSWORD --plain 2>/dev/null)
    APEX_PASSWORD=$(infisical secrets get oracle_apex_admin_password --plain 2>/dev/null || infisical secrets get ORACLE_APEX_ADMIN_PASSWORD --plain 2>/dev/null)

    if [ -z "$DB_PASSWORD" ] || [ -z "$APEX_PASSWORD" ]; then
        log "ERROR: Failed to fetch secrets from Infisical"
        echo -e "${RED}Error: Failed to fetch secrets!${NC}"
        echo "Please verify these secrets exist: oracle_db_password, oracle_apex_admin_password"
        exit 1
    fi

    sed -i "s/^ENV_DB_PASSWORD=.*/ENV_DB_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_DB_DEFAULT_PASSWORD=.*/ENV_DB_DEFAULT_PASSWORD=$DB_PASSWORD/" .env
    sed -i "s/^ENV_APEX_ADMIN_PASSWORD=.*/ENV_APEX_ADMIN_PASSWORD=$APEX_PASSWORD/" .env

    log "Infisical secrets fetched and configured successfully"
    echo -e "${GREEN}✓${NC} Secrets fetched and configured"

else
    log "Using passwords from .env file"
    echo ""
    echo -e "${BOLD}Checking passwords from .env file${NC}"
    source .env
    if [ -z "$ENV_DB_PASSWORD" ] || [ -z "$ENV_APEX_ADMIN_PASSWORD" ]; then
        log "ERROR: Passwords not configured in .env file"
        echo -e "${RED}Error: Passwords are not configured in .env file!${NC}"
        exit 1
    fi
    log "Passwords found in .env file"
    echo -e "${GREEN}✓${NC} Passwords found in .env file"
fi

# Update ORDS mode and Tomcat version in .env
log "Saving configuration to .env file..."
sed -i "s/^ENV_ORDS_DEPLOYMENT_MODE=.*/ENV_ORDS_DEPLOYMENT_MODE=$ORDS_MODE/" .env
sed -i "s/^ENV_SECRETS_PROVIDER=.*/ENV_SECRETS_PROVIDER=$SECRET_PROVIDER/" .env
sed -i "s/^ENV_TOMCAT_VERSION=.*/ENV_TOMCAT_VERSION=$TOMCAT_VERSION/" .env

# Save base image selection to .env
if grep -q "^ENV_BASE_IMAGE=" .env 2>/dev/null; then
    sed -i "s/^ENV_BASE_IMAGE=.*/ENV_BASE_IMAGE=$BASE_IMAGE/" .env
else
    echo "" >> .env
    echo "# Base Image Selection" >> .env
    echo "ENV_BASE_IMAGE=$BASE_IMAGE" >> .env
fi

if grep -q "^ENV_DOCKERFILE=" .env 2>/dev/null; then
    sed -i "s/^ENV_DOCKERFILE=.*/ENV_DOCKERFILE=$DOCKERFILE/" .env
else
    echo "ENV_DOCKERFILE=$DOCKERFILE" >> .env
fi

# Save database version selection to .env
if grep -q "^ENV_DB_VERSION=" .env 2>/dev/null; then
    sed -i "s/^ENV_DB_VERSION=.*/ENV_DB_VERSION=$DB_VERSION/" .env
else
    echo "" >> .env
    echo "# Database Version Selection" >> .env
    echo "ENV_DB_VERSION=$DB_VERSION" >> .env
fi

if grep -q "^ENV_DB_IMAGE=" .env 2>/dev/null; then
    sed -i "s|^ENV_DB_IMAGE=.*|ENV_DB_IMAGE=$DB_IMAGE|" .env
else
    echo "ENV_DB_IMAGE=$DB_IMAGE" >> .env
fi

# Update SID and PDB based on database version
sed -i "s/^ENV_DB_SID=.*/ENV_DB_SID=$DB_SID/" .env
sed -i "s/^ENV_DB_SERVICE=.*/ENV_DB_SERVICE=$DB_PDB/" .env
log "Configuration saved to .env file"

################################################################################
# Step 5: Clean and Build Containers
################################################################################
log "STEP 6: Cleaning and Building Containers"
log "Configuration summary:"
log "  Base image: $BASE_IMAGE"
log "  Database: Oracle $DB_VERSION ($DB_IMAGE)"
log "  ORDS mode: $ORDS_MODE"
log "  Secret provider: $SECRET_PROVIDER"

echo ""
echo -e "${BLUE}[5/8]${NC} ${BOLD}Cleaning and Building Containers${NC}"
echo ""

# Stop and remove existing containers and volumes
log "Stopping existing containers..."
echo "Stopping existing containers..."
podman-compose down -v 2>&1 | tee -a "$INSTALL_LOG" || true

# Remove old images to force fresh build
log "Removing old images..."
echo "Removing old images..."
podman rmi -f apex-oracle-server:latest 2>&1 | tee -a "$INSTALL_LOG" || true
podman rmi -f baw-builder:latest 2>&1 | tee -a "$INSTALL_LOG" || true
podman rmi -f localhost/apex-oracle-server:latest 2>&1 | tee -a "$INSTALL_LOG" || true
podman rmi -f localhost/baw-builder:latest 2>&1 | tee -a "$INSTALL_LOG" || true

echo ""
log "Building containers with $BASE_IMAGE base image and Oracle $DB_VERSION database..."
echo "Building containers with $BASE_IMAGE base image and Oracle $DB_VERSION database..."
echo "(this may take several minutes)"
echo ""

log "Starting container build (podman-compose build --no-cache)..."
echo "======== Container Build Output ========" >> "$INSTALL_LOG"
podman-compose -f docker-compose.yml build --no-cache 2>&1 | while read line; do
    # Log all lines to file
    echo "$line" >> "$INSTALL_LOG"
    # Show only important lines to console
    if [[ "$line" == *"STEP"* ]] || [[ "$line" == *"Successfully"* ]] || [[ "$line" == *"--->"* ]]; then
        echo "$line"
    fi
done
echo "======== End Container Build Output ========" >> "$INSTALL_LOG"

log "Container build completed"
echo ""
echo -e "${GREEN}✓${NC} Containers built"

################################################################################
# Step 6: Start Containers
################################################################################
log "STEP 7: Starting Containers"
echo ""
echo -e "${BLUE}[6/8]${NC} ${BOLD}Starting Containers${NC}"
echo ""

log "Starting containers with podman-compose up -d..."
podman-compose up -d 2>&1 | tee -a "$INSTALL_LOG"

echo ""
log "Waiting for database to start..."
echo "Waiting for database to start..."

# Wait for database to be healthy
for i in {1..60}; do
    if podman exec apex-oracle-database /opt/oracle/checkDBStatus.sh &>/dev/null; then
        log "Database started successfully (check $i/60)"
        echo -e "${GREEN}✓${NC} Database started"
        break
    fi
    echo -n "."
    sleep 5
    if [ $i -eq 60 ]; then
        log "WARNING: Database startup timeout reached (60 attempts)"
    fi
done

################################################################################
# Step 7: Install APEX in Database Container
################################################################################
log "STEP 8: Installing APEX in Database Container"
echo ""
echo -e "${BLUE}[7/8]${NC} ${BOLD}Installing APEX in Database Container${NC}"
echo ""
echo -e "Grab a cup of coffee and relax..."
echo -e "   Downloading and installing Oracle APEX (this takes 5-10 minutes)..."
echo ""

# Copy APEX install script to database container and run it
APEX_DB_SCRIPT="./src/scripts/oracle/apex/install-db.sh"
if [ -f "$APEX_DB_SCRIPT" ]; then
    log "Found APEX database install script: $APEX_DB_SCRIPT"
    # Copy script to database container
    log "Copying APEX install script to database container..."
    podman cp "$APEX_DB_SCRIPT" apex-oracle-database:/tmp/install-apex-db.sh

    # Run APEX installation from database container
    log "Running APEX installation in database container..."
    echo "======== APEX Database Installation Output ========" >> "$INSTALL_LOG"
    if podman exec apex-oracle-database bash /tmp/install-apex-db.sh 2>&1 | tee -a "$INSTALL_LOG" | tee /tmp/apex-db-install.log; then
        echo "======== End APEX Database Installation Output ========" >> "$INSTALL_LOG"
        log "APEX database installation completed successfully"
        echo ""
        echo -e "${GREEN}✓${NC} APEX database installation completed"
    else
        echo "======== End APEX Database Installation Output ========" >> "$INSTALL_LOG"
        log "ERROR: APEX database installation failed!"
        echo ""
        echo -e "${RED}APEX database installation failed!${NC}"
        echo "Check logs: /tmp/apex-db-install.log"
        exit 1
    fi
else
    log "WARNING: APEX database install script not found at $APEX_DB_SCRIPT"
    echo -e "${YELLOW}Warning: APEX database install script not found at $APEX_DB_SCRIPT${NC}"
    echo "Falling back to server container installation..."
    log "Falling back to server container installation (legacy mode)..."

    # Wait for server container to install APEX (legacy mode)
    podman logs -f apex-oracle-server 2>&1 &
    LOG_PID=$!

    for i in {1..180}; do
        if podman logs apex-oracle-server 2>&1 | grep -q "ORDS Deployment Mode:\|Installation Complete\|APEX Access URLs"; then
            log "APEX installation completed via server container (legacy mode)"
            echo ""
            echo -e "${GREEN}✓${NC} APEX installation completed"
            kill $LOG_PID 2>/dev/null
            break
        fi
        if podman logs apex-oracle-server 2>&1 | grep -q "FATAL\|installation failed"; then
            log "ERROR: APEX installation failed via server container"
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
# Step 8: Start ORDS in Server Container
################################################################################
log "STEP 9: Starting ORDS in Server Container"
echo ""
echo -e "${BLUE}[8/8]${NC} ${BOLD}Starting ORDS in Server Container${NC}"
echo ""
echo "Installing and starting ORDS..."

# Copy and run ORDS setup in server container
ORDS_SCRIPT="./src/scripts/oracle/apex/install-ords.sh"
if [ -f "$ORDS_SCRIPT" ]; then
    log "Found ORDS install script: $ORDS_SCRIPT"
    log "Copying ORDS install script to server container..."
    podman cp "$ORDS_SCRIPT" apex-oracle-server:/tmp/install-ords.sh
fi

log "Running ORDS installation in server container..."
echo "======== ORDS Installation Output ========" >> "$INSTALL_LOG"
if podman exec apex-oracle-server bash -c '/tmp/install-ords.sh' 2>&1 | tee -a "$INSTALL_LOG" | tee /tmp/ords-install.log; then
    echo "======== End ORDS Installation Output ========" >> "$INSTALL_LOG"
    log "ORDS installation completed successfully"
    echo ""
    echo -e "${GREEN}✓${NC} ORDS installation completed"
else
    echo "======== End ORDS Installation Output ========" >> "$INSTALL_LOG"
    log "WARNING: ORDS installation had warnings or errors"
    echo ""
    echo -e "${YELLOW}!${NC} ORDS installation had warnings (check logs)"
fi

################################################################################
# Complete!
################################################################################
log "================================================================================"
log "INSTALLATION COMPLETE"
log "================================================================================"
log "Finished: $(date '+%Y-%m-%d %H:%M:%S')"
log ""
log "Final Configuration:"
log "  Base Image: $BASE_IMAGE"
log "  Database: Oracle $DB_VERSION"
log "  Database SID: $DB_SID"
log "  Database PDB: $DB_PDB"
log "  ORDS Mode: $ORDS_MODE"
log "  Secret Provider: $SECRET_PROVIDER"
if [ -n "$DEV_WORKSPACE" ]; then
    log "  Developer Workspace: $DEV_WORKSPACE"
    log "  Developer Username: $DEV_USERNAME"
    log "  Developer Email: $DEV_EMAIL"
fi
log ""
log "Access URLs:"
log "  APEX HTTPS: https://localhost:9443/ords/apex"
log "  APEX HTTP: http://localhost:9080/ords/apex"
log "  APEX Admin: https://localhost:9443/ords/apex_admin"
log ""
log "Log file location: $INSTALL_LOG"

echo ""
echo ""
echo -e "${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
echo -e "${BOLD}║                    Installation Complete!                        ║${NC}"
echo -e "${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${GREEN}APEX Access:${NC}"
echo "  HTTPS: https://localhost:9443/ords/apex (default)"
echo ""
echo -e "${GREEN}APEX Admin:${NC}"
echo "  URL:      https://localhost:9443/ords/apex_admin"
echo "  Username: ADMIN"
echo ""
echo -e "${GREEN}HTTP (fallback):${NC}"
echo "  If HTTPS doesn't work, switch to HTTP:"
echo "    podman exec -it apex-oracle-server bash"
echo "    stop-ords && start-ords"
echo "  Then access: http://localhost:9080/ords/apex"
echo ""
echo -e "${YELLOW}Note:${NC} HTTPS uses self-signed certificate - accept browser warning"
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
echo -e "${GREEN}Installation Log:${NC}"
echo "  $INSTALL_LOG"
echo ""
