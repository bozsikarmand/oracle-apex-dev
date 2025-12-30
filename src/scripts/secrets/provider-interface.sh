#!/bin/bash
################################################################################
# Secret Provider Interface
# Unified interface for loading secrets from any provider
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors
if [ -f "$SCRIPT_DIR/../backbone/utils/colors.sh" ]; then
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
            source "$SCRIPT_DIR/providers/manual.sh"
            load_manual_secrets
            ;;
        bitwarden|vaultwarden)
            source "$SCRIPT_DIR/providers/bitwarden.sh"
            load_bitwarden_secrets
            ;;
        infisical|infisical-selfhosted)
            source "$SCRIPT_DIR/providers/infisical.sh"
            load_infisical_secrets
            ;;
        env)
            # Just validate the existing environment variables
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
    source "$SCRIPT_DIR/validate-password.sh"
    validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"
}

################################################################################
# Export secrets to a temporary file (for container injection)
################################################################################
export_secrets_to_file() {
    local output_file="${1:-/tmp/.secrets.env}"

    # Create file with restricted permissions
    touch "$output_file"
    chmod 600 "$output_file"

    # Write secrets
    cat > "$output_file" << EOF
# Auto-generated secrets file - DO NOT COMMIT
# Generated at: $(date -Iseconds)
BAW_DB_PASSWORD='$BAW_DB_PASSWORD'
BAW_APEX_ADMIN_PASSWORD='$BAW_APEX_ADMIN_PASSWORD'
EOF

    echo -e "${GREEN}[OK]${NC} Secrets exported to $output_file"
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
        --validate)
            validate_secrets
            ;;
        --status)
            show_provider_status
            ;;
        --export)
            validate_secrets && export_secrets_to_file "${2:-/tmp/.secrets.env}"
            ;;
        --clear)
            clear_secrets
            ;;
        *)
            echo "Secret Provider Interface"
            echo ""
            echo "Usage:"
            echo "  $0 --load           Load secrets from configured provider"
            echo "  $0 --validate       Validate current secrets"
            echo "  $0 --status         Show provider status"
            echo "  $0 --export [file]  Export secrets to file"
            echo "  $0 --clear          Clear secrets from environment"
            echo ""
            echo "Set SECRETS_PROVIDER to choose provider:"
            echo "  export SECRETS_PROVIDER=manual"
            echo "  export SECRETS_PROVIDER=bitwarden"
            echo "  export SECRETS_PROVIDER=infisical"
            ;;
    esac
fi
