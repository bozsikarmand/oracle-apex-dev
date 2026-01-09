#!/bin/bash
################################################################################
# Secret Provider Interface
# Unified interface for loading secrets from any provider
#
# Secrets are stored in Podman secrets for secure container access.
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors
if [ -f "$SCRIPT_DIR/../backbone/utils/colors.sh" ]; then
    # shellcheck disable=SC1091
    source "$SCRIPT_DIR/../backbone/utils/colors.sh"
else
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m'
fi

################################################################################
# Load secrets based on provider
################################################################################
load_secrets() {
    local provider="${SECRETS_PROVIDER:-}"

    if [ -z "$provider" ]; then
        echo -e "${RED}[ERROR]${NC} SECRETS_PROVIDER not set"
        echo ""
        echo "Available providers:"
        echo "  - manual              Interactive password entry"
        echo "  - bitwarden           Bitwarden Secrets Manager (cloud)"
        echo "  - vaultwarden         Vaultwarden (self-hosted)"
        echo "  - infisical           Infisical (cloud)"
        echo "  - infisical-selfhosted Infisical (self-hosted)"
        echo "  - env                 Environment variables"
        return 1
    fi

    echo -e "${BLUE}Loading secrets using provider: $provider${NC}"
    echo ""

    case "$provider" in
        manual)
            # shellcheck disable=SC1091
            source "$SCRIPT_DIR/providers/manual.sh"
            load_manual_secrets
            ;;
        bitwarden|vaultwarden)
            # shellcheck disable=SC1091
            source "$SCRIPT_DIR/providers/bitwarden.sh"
            load_bitwarden_secrets
            ;;
        infisical|infisical-selfhosted)
            # shellcheck disable=SC1091
            source "$SCRIPT_DIR/providers/infisical.sh"
            load_infisical_secrets
            ;;
        env)
            # Just validate the existing environment variables
            # shellcheck disable=SC1091
            source "$SCRIPT_DIR/validate-password.sh"
            if validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"; then
                echo -e "${GREEN}[OK]${NC} Environment variables validated"
            else
                echo -e "${RED}[ERROR]${NC} Environment variable passwords do not meet requirements"
                return 1
            fi
            ;;
        *)
            echo -e "${RED}[ERROR]${NC} Unknown provider: $provider"
            return 1
            ;;
    esac
}

################################################################################
# Validate that all required secrets are set
################################################################################
validate_secrets() {
    local has_errors=0

    if [ -z "$BAW_DB_PASSWORD" ]; then
        echo -e "${RED}[ERROR]${NC} BAW_DB_PASSWORD is not set"
        has_errors=1
    fi

    if [ -z "$BAW_APEX_ADMIN_PASSWORD" ]; then
        echo -e "${RED}[ERROR]${NC} BAW_APEX_ADMIN_PASSWORD is not set"
        has_errors=1
    fi

    if [ $has_errors -eq 1 ]; then
        return 1
    fi

    # Validate password strength
    # shellcheck disable=SC1091
    source "$SCRIPT_DIR/validate-password.sh"
    validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"
}

################################################################################
# Podman Secrets Configuration
################################################################################
SECRET_PREFIX="apex-dev"

################################################################################
# Create a podman secret
# Usage: create_podman_secret "secret_name" "value"
################################################################################
create_podman_secret() {
    local name="${SECRET_PREFIX}_$1"
    local value="$2"

    if [ -z "$value" ]; then
        echo -e "${YELLOW}[WARN]${NC} Empty value for secret $name, skipping"
        return 1
    fi

    # Remove existing secret if it exists
    podman secret rm "$name" 2>/dev/null || true

    # Create new secret
    if echo -n "$value" | podman secret create "$name" - >/dev/null 2>&1; then
        echo -e "${GREEN}[OK]${NC} Created secret: $name"
        return 0
    else
        echo -e "${RED}[ERROR]${NC} Failed to create secret: $name"
        return 1
    fi
}

################################################################################
# Export secrets to Podman secrets (replaces export_secrets_to_file)
################################################################################
export_secrets_to_podman() {
    echo -e "${BLUE}Creating Podman secrets...${NC}"

    local failed=0

    create_podman_secret "db_password" "$BAW_DB_PASSWORD" || ((failed++))
    create_podman_secret "apex_admin_password" "$BAW_APEX_ADMIN_PASSWORD" || ((failed++))
    create_podman_secret "apex_public_user_password" "${BAW_APEX_PUBLIC_USER_PASSWORD:-$BAW_APEX_ADMIN_PASSWORD}" || ((failed++))
    create_podman_secret "apex_listener_password" "${BAW_APEX_LISTENER_PASSWORD:-$BAW_APEX_ADMIN_PASSWORD}" || ((failed++))
    create_podman_secret "apex_rest_public_user_password" "${BAW_APEX_REST_PUBLIC_USER_PASSWORD:-$BAW_APEX_ADMIN_PASSWORD}" || ((failed++))
    create_podman_secret "dev_password" "${BAW_DEV_PASSWORD:-$BAW_DB_PASSWORD}" || ((failed++))
    create_podman_secret "workspace_password" "${BAW_WORKSPACE_PASSWORD:-$BAW_DB_PASSWORD}" || ((failed++))
    create_podman_secret "lib_password" "${BAW_LIB_PASSWORD:-$BAW_DB_PASSWORD}" || ((failed++))
    create_podman_secret "lib_log_password" "${BAW_LIB_LOG_PASSWORD:-$BAW_DB_PASSWORD}" || ((failed++))

    if [ $failed -eq 0 ]; then
        echo -e "${GREEN}[OK]${NC} All Podman secrets created successfully"
    else
        echo -e "${YELLOW}[WARN]${NC} Some secrets failed to create ($failed failures)"
    fi

    return $failed
}

################################################################################
# Load secrets from Podman secrets (inside container)
################################################################################
load_secrets_from_podman() {
    local secret_path="/run/secrets"

    if [ ! -d "$secret_path" ]; then
        echo -e "${RED}[ERROR]${NC} Secrets directory not found: $secret_path"
        return 1
    fi

    # Load each secret if file exists
    [ -f "${secret_path}/${SECRET_PREFIX}_db_password" ] && export BAW_DB_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_db_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_apex_admin_password" ] && export BAW_APEX_ADMIN_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_apex_admin_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_apex_public_user_password" ] && export BAW_APEX_PUBLIC_USER_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_apex_public_user_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_apex_listener_password" ] && export BAW_APEX_LISTENER_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_apex_listener_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_apex_rest_public_user_password" ] && export BAW_APEX_REST_PUBLIC_USER_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_apex_rest_public_user_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_dev_password" ] && export BAW_DEV_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_dev_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_workspace_password" ] && export BAW_WORKSPACE_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_workspace_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_lib_password" ] && export BAW_LIB_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_lib_password")
    [ -f "${secret_path}/${SECRET_PREFIX}_lib_log_password" ] && export BAW_LIB_LOG_PASSWORD=$(cat "${secret_path}/${SECRET_PREFIX}_lib_log_password")

    echo -e "${GREEN}[OK]${NC} Secrets loaded from Podman secrets"
}

################################################################################
# List all project secrets
################################################################################
list_podman_secrets() {
    echo -e "${BLUE}Project secrets (prefix: ${SECRET_PREFIX}_):${NC}"
    podman secret ls --format "table {{.Name}}\t{{.CreatedAt}}" | grep "^${SECRET_PREFIX}_" || echo "  No secrets found"
}

################################################################################
# Delete all project secrets
################################################################################
delete_podman_secrets() {
    echo -e "${BLUE}Deleting project secrets...${NC}"
    local secrets
    secrets=$(podman secret ls --format "{{.Name}}" | grep "^${SECRET_PREFIX}_" || true)
    if [ -n "$secrets" ]; then
        echo "$secrets" | xargs -r podman secret rm 2>/dev/null || true
        echo -e "${GREEN}[OK]${NC} Deleted project secrets"
    else
        echo "  No secrets to delete"
    fi
}

################################################################################
# Clear secrets from environment (for security)
################################################################################
clear_secrets() {
    unset BAW_DB_PASSWORD
    unset BAW_APEX_ADMIN_PASSWORD

    # Also clear provider credentials
    unset BWS_ACCESS_TOKEN
    unset INFISICAL_TOKEN

    echo -e "${GREEN}[OK]${NC} Secrets cleared from environment"
}

################################################################################
# Show provider status
################################################################################
show_provider_status() {
    echo -e "${BLUE}Secret Provider Status${NC}"
    echo ""

    echo "Current provider: ${SECRETS_PROVIDER:-not set}"
    echo ""

    # Check Bitwarden
    echo -n "Bitwarden: "
    if command -v bws &> /dev/null; then
        echo -e "${GREEN}CLI installed${NC}"
        if [ -n "$BWS_ACCESS_TOKEN" ]; then
            echo "  - Access token: configured"
        fi
        if [ -n "$BWS_PROJECT_ID" ]; then
            echo "  - Project ID: $BWS_PROJECT_ID"
        fi
        if [ -n "$BWS_API_URL" ]; then
            echo "  - API URL: $BWS_API_URL (Vaultwarden)"
        fi
    else
        echo -e "${YELLOW}CLI not installed${NC}"
    fi

    echo ""

    # Check Infisical
    echo -n "Infisical: "
    if command -v infisical &> /dev/null; then
        echo -e "${GREEN}CLI installed${NC}"
        if [ -n "$INFISICAL_TOKEN" ]; then
            echo "  - Token: configured"
        fi
        if [ -n "$INFISICAL_PROJECT_ID" ]; then
            echo "  - Project ID: $INFISICAL_PROJECT_ID"
        fi
        if [ -n "$INFISICAL_ENVIRONMENT" ]; then
            echo "  - Environment: $INFISICAL_ENVIRONMENT"
        fi
        if [ -n "$INFISICAL_API_URL" ]; then
            echo "  - API URL: $INFISICAL_API_URL (self-hosted)"
        fi
    else
        echo -e "${YELLOW}CLI not installed${NC}"
    fi

    echo ""

    # Check environment secrets
    echo -n "Environment secrets: "
    if [ -n "$BAW_DB_PASSWORD" ] && [ -n "$BAW_APEX_ADMIN_PASSWORD" ]; then
        echo -e "${GREEN}configured${NC}"
    else
        echo -e "${YELLOW}not configured${NC}"
    fi
}

################################################################################
# Main
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --load)
            load_secrets
            ;;
        --load-podman)
            load_secrets_from_podman
            ;;
        --validate)
            validate_secrets
            ;;
        --status)
            show_provider_status
            ;;
        --export)
            validate_secrets && export_secrets_to_podman
            ;;
        --list)
            list_podman_secrets
            ;;
        --delete)
            delete_podman_secrets
            ;;
        --clear)
            clear_secrets
            ;;
        *)
            echo "Secret Provider Interface"
            echo ""
            echo "Usage:"
            echo "  $0 --load              Load secrets from configured provider"
            echo "  $0 --load-podman       Load secrets from Podman secrets (inside container)"
            echo "  $0 --validate          Validate current secrets"
            echo "  $0 --status            Show provider status"
            echo "  $0 --export            Export secrets to Podman secrets"
            echo "  $0 --list              List Podman secrets"
            echo "  $0 --delete            Delete Podman secrets"
            echo "  $0 --clear             Clear secrets from environment"
            echo ""
            echo "Set SECRETS_PROVIDER to choose provider:"
            echo "  export SECRETS_PROVIDER=manual"
            echo "  export SECRETS_PROVIDER=bitwarden"
            echo "  export SECRETS_PROVIDER=infisical"
            echo ""
            echo "Secrets are stored in Podman secrets for secure container access."
            ;;
    esac
fi
