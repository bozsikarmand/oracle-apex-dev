#!/bin/bash
################################################################################
# Secret Provider Selection
# Interactive selection of secret management provider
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
    CYAN='\033[0;36m'
    BOLD='\033[1m'
    NC='\033[0m'
fi

################################################################################
# Auto-detect provider from environment
################################################################################
detect_provider() {
    # Check for Bitwarden
    if [ -n "$BWS_ACCESS_TOKEN" ] && [ -n "$BWS_PROJECT_ID" ]; then
        if [ -n "$BWS_API_URL" ]; then
            echo "vaultwarden"
        else
            echo "bitwarden"
        fi
        return 0
    fi

    # Check for Infisical
    if [ -n "$INFISICAL_TOKEN" ] && [ -n "$INFISICAL_PROJECT_ID" ]; then
        if [ -n "$INFISICAL_API_URL" ]; then
            echo "infisical-selfhosted"
        else
            echo "infisical"
        fi
        return 0
    fi

    # Check for pre-configured environment passwords
    if [ -n "$BAW_DB_PASSWORD" ] && [ -n "$BAW_APEX_ADMIN_PASSWORD" ]; then
        echo "env"
        return 0
    fi

    # No provider detected
    echo ""
    return 1
}

################################################################################
# Interactive provider selection
################################################################################
select_secret_provider() {
    echo ""
    echo -e "${BOLD}========================================"
    echo -e " Secret Manager Selection"
    echo -e "========================================${NC}"
    echo ""
    echo "Choose how to provide secrets for installation:"
    echo ""
    echo -e "  ${CYAN}1)${NC} Manual Entry (interactive prompts)"
    echo -e "  ${CYAN}2)${NC} Bitwarden Secrets Manager (cloud)"
    echo -e "  ${CYAN}3)${NC} Vaultwarden (self-hosted Bitwarden)"
    echo -e "  ${CYAN}4)${NC} Infisical (cloud)"
    echo -e "  ${CYAN}5)${NC} Infisical (self-hosted)"
    echo -e "  ${CYAN}6)${NC} Environment Variables (pre-configured)"
    echo ""

    while true; do
        read -r -p "Selection [1-6]: " choice

        case $choice in
            1)
                export SECRETS_PROVIDER="manual"
                echo -e "${GREEN}[OK]${NC} Using manual password entry"
                return 0
                ;;
            2)
                export SECRETS_PROVIDER="bitwarden"
                if ! check_bitwarden_config; then
                    configure_bitwarden
                fi
                return 0
                ;;
            3)
                export SECRETS_PROVIDER="vaultwarden"
                if ! check_vaultwarden_config; then
                    configure_vaultwarden
                fi
                return 0
                ;;
            4)
                export SECRETS_PROVIDER="infisical"
                if ! check_infisical_config; then
                    configure_infisical
                fi
                return 0
                ;;
            5)
                export SECRETS_PROVIDER="infisical-selfhosted"
                if ! check_infisical_selfhosted_config; then
                    configure_infisical_selfhosted
                fi
                return 0
                ;;
            6)
                export SECRETS_PROVIDER="env"
                if ! check_env_config; then
                    echo -e "${RED}[ERROR]${NC} Environment variables not configured"
                    echo "Required: BAW_DB_PASSWORD, BAW_APEX_ADMIN_PASSWORD"
                    return 1
                fi
                echo -e "${GREEN}[OK]${NC} Using environment variables"
                return 0
                ;;
            *)
                echo -e "${RED}Invalid selection. Please enter 1-6.${NC}"
                ;;
        esac
    done
}

################################################################################
# Provider configuration checks
################################################################################
check_bitwarden_config() {
    if [ -z "$BWS_ACCESS_TOKEN" ] || [ -z "$BWS_PROJECT_ID" ]; then
        return 1
    fi
    # Verify bws CLI is installed
    if ! command -v bws &> /dev/null; then
        echo -e "${YELLOW}[WARN]${NC} bws CLI not found"
        return 1
    fi
    echo -e "${GREEN}[OK]${NC} Bitwarden Secrets Manager configured"
    return 0
}

check_vaultwarden_config() {
    if [ -z "$BWS_ACCESS_TOKEN" ] || [ -z "$BWS_PROJECT_ID" ] || [ -z "$BWS_API_URL" ]; then
        return 1
    fi
    if ! command -v bws &> /dev/null; then
        echo -e "${YELLOW}[WARN]${NC} bws CLI not found"
        return 1
    fi
    echo -e "${GREEN}[OK]${NC} Vaultwarden configured at $BWS_API_URL"
    return 0
}

check_infisical_config() {
    if [ -z "$INFISICAL_TOKEN" ] || [ -z "$INFISICAL_PROJECT_ID" ]; then
        return 1
    fi
    if ! command -v infisical &> /dev/null; then
        echo -e "${YELLOW}[WARN]${NC} Infisical CLI not found"
        return 1
    fi
    echo -e "${GREEN}[OK]${NC} Infisical configured"
    return 0
}

check_infisical_selfhosted_config() {
    if [ -z "$INFISICAL_TOKEN" ] || [ -z "$INFISICAL_PROJECT_ID" ] || [ -z "$INFISICAL_API_URL" ]; then
        return 1
    fi
    if ! command -v infisical &> /dev/null; then
        echo -e "${YELLOW}[WARN]${NC} Infisical CLI not found"
        return 1
    fi
    echo -e "${GREEN}[OK]${NC} Infisical (self-hosted) configured at $INFISICAL_API_URL"
    return 0
}

check_env_config() {
    if [ -z "$BAW_DB_PASSWORD" ] || [ -z "$BAW_APEX_ADMIN_PASSWORD" ]; then
        return 1
    fi
    return 0
}

################################################################################
# Provider configuration prompts
################################################################################
configure_bitwarden() {
    echo ""
    echo -e "${BLUE}Bitwarden Secrets Manager Configuration${NC}"
    echo ""

    if ! command -v bws &> /dev/null; then
        echo -e "${YELLOW}bws CLI not installed. Install it first:${NC}"
        echo "  ./src/scripts/setup/setup-bitwarden.sh"
        echo ""
        read -r -p "Press Enter after installing bws CLI..."
    fi

    read -r -p "BWS Access Token: " -s BWS_ACCESS_TOKEN
    echo ""
    export BWS_ACCESS_TOKEN

    read -r -p "BWS Project ID: " BWS_PROJECT_ID
    export BWS_PROJECT_ID

    echo ""
    echo "Testing connection..."
    if bws secret list --access-token "$BWS_ACCESS_TOKEN" &> /dev/null; then
        echo -e "${GREEN}[OK]${NC} Connected to Bitwarden Secrets Manager"
    else
        echo -e "${RED}[ERROR]${NC} Failed to connect. Check your credentials."
        return 1
    fi
}

configure_vaultwarden() {
    echo ""
    echo -e "${BLUE}Vaultwarden (Self-hosted Bitwarden) Configuration${NC}"
    echo ""

    if ! command -v bws &> /dev/null; then
        echo -e "${YELLOW}bws CLI not installed. Install it first:${NC}"
        echo "  ./src/scripts/setup/setup-bitwarden.sh"
        echo ""
        read -r -p "Press Enter after installing bws CLI..."
    fi

    read -r -p "Vaultwarden URL (e.g., https://vault.example.com): " BWS_API_URL
    export BWS_API_URL

    read -r -p "BWS Access Token: " -s BWS_ACCESS_TOKEN
    echo ""
    export BWS_ACCESS_TOKEN

    read -r -p "BWS Project ID: " BWS_PROJECT_ID
    export BWS_PROJECT_ID

    echo ""
    echo "Testing connection..."
    if bws --server-url "$BWS_API_URL" secret list --access-token "$BWS_ACCESS_TOKEN" &> /dev/null; then
        echo -e "${GREEN}[OK]${NC} Connected to Vaultwarden at $BWS_API_URL"
    else
        echo -e "${RED}[ERROR]${NC} Failed to connect. Check your credentials and URL."
        return 1
    fi
}

configure_infisical() {
    echo ""
    echo -e "${BLUE}Infisical Configuration${NC}"
    echo ""

    if ! command -v infisical &> /dev/null; then
        echo -e "${YELLOW}Infisical CLI not installed. Install it first:${NC}"
        echo "  ./src/scripts/setup/setup-infisical.sh"
        echo ""
        read -r -p "Press Enter after installing Infisical CLI..."
    fi

    read -r -p "Infisical Token (Universal Auth): " -s INFISICAL_TOKEN
    echo ""
    export INFISICAL_TOKEN

    read -r -p "Infisical Project ID: " INFISICAL_PROJECT_ID
    export INFISICAL_PROJECT_ID

    read -r -p "Environment [dev]: " INFISICAL_ENVIRONMENT
    INFISICAL_ENVIRONMENT="${INFISICAL_ENVIRONMENT:-dev}"
    export INFISICAL_ENVIRONMENT

    echo ""
    echo "Testing connection..."
    if infisical secrets --token "$INFISICAL_TOKEN" --projectId "$INFISICAL_PROJECT_ID" --env "$INFISICAL_ENVIRONMENT" &> /dev/null; then
        echo -e "${GREEN}[OK]${NC} Connected to Infisical"
    else
        echo -e "${RED}[ERROR]${NC} Failed to connect. Check your credentials."
        return 1
    fi
}

configure_infisical_selfhosted() {
    echo ""
    echo -e "${BLUE}Infisical (Self-hosted) Configuration${NC}"
    echo ""

    if ! command -v infisical &> /dev/null; then
        echo -e "${YELLOW}Infisical CLI not installed. Install it first:${NC}"
        echo "  ./src/scripts/setup/setup-infisical.sh"
        echo ""
        read -r -p "Press Enter after installing Infisical CLI..."
    fi

    read -r -p "Infisical Server URL (e.g., https://infisical.example.com): " INFISICAL_API_URL
    export INFISICAL_API_URL

    read -r -p "Infisical Token (Universal Auth): " -s INFISICAL_TOKEN
    echo ""
    export INFISICAL_TOKEN

    read -r -p "Infisical Project ID: " INFISICAL_PROJECT_ID
    export INFISICAL_PROJECT_ID

    read -r -p "Environment [dev]: " INFISICAL_ENVIRONMENT
    INFISICAL_ENVIRONMENT="${INFISICAL_ENVIRONMENT:-dev}"
    export INFISICAL_ENVIRONMENT

    echo ""
    echo "Testing connection..."
    if infisical secrets --domain "$INFISICAL_API_URL" --token "$INFISICAL_TOKEN" --projectId "$INFISICAL_PROJECT_ID" --env "$INFISICAL_ENVIRONMENT" &> /dev/null; then
        echo -e "${GREEN}[OK]${NC} Connected to Infisical at $INFISICAL_API_URL"
    else
        echo -e "${RED}[ERROR]${NC} Failed to connect. Check your credentials and URL."
        return 1
    fi
}

################################################################################
# Main
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    # Try auto-detection first
    detected=$(detect_provider)
    if [ -n "$detected" ]; then
        echo -e "${GREEN}[OK]${NC} Auto-detected provider: $detected"
        export SECRETS_PROVIDER="$detected"
    else
        # Interactive selection
        select_secret_provider
    fi

    echo ""
    echo "Selected provider: $SECRETS_PROVIDER"
fi
