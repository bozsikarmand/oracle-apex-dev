#!/bin/bash
################################################################################
# Bitwarden Secrets Manager Provider
# Retrieves secrets from Bitwarden Secrets Manager (cloud or Vaultwarden)
#
# Documentation:
# - https://bitwarden.com/help/secrets-manager-cli/
# - https://bitwarden.com/help/secrets-manager-quick-start/
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source validation script
source "$SCRIPT_DIR/../validate-password.sh"

# Source colors
if [ -f "$SCRIPT_DIR/../../backbone/utils/colors.sh" ]; then
    source "$SCRIPT_DIR/../../backbone/utils/colors.sh"
else
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    NC='\033[0m'
fi

################################################################################
# Required environment variables:
# - BWS_ACCESS_TOKEN: Machine account access token
# - BWS_PROJECT_ID: Project containing the secrets
# Optional:
# - BWS_API_URL: For self-hosted Vaultwarden
################################################################################

################################################################################
# Check prerequisites
################################################################################
check_bws_prerequisites() {
    # Check if bws CLI is installed
    if ! command -v bws &> /dev/null; then
        echo -e "${RED}[ERROR]${NC} bws CLI is not installed"
        echo ""
        echo "Install with:"
        echo "  ./src/scripts/setup/setup-bitwarden.sh"
        echo ""
        echo "Or manually:"
        echo "  curl -L https://github.com/bitwarden/sdk/releases/latest/download/bws-x86_64-unknown-linux-gnu.zip -o bws.zip"
        echo "  unzip bws.zip && chmod +x bws && sudo mv bws /usr/local/bin/"
        return 1
    fi

    # Check for access token
    if [ -z "$BWS_ACCESS_TOKEN" ]; then
        echo -e "${RED}[ERROR]${NC} BWS_ACCESS_TOKEN is not set"
        echo ""
        echo "Set your access token:"
        echo "  export BWS_ACCESS_TOKEN='your-access-token'"
        return 1
    fi

    # Check for project ID
    if [ -z "$BWS_PROJECT_ID" ]; then
        echo -e "${RED}[ERROR]${NC} BWS_PROJECT_ID is not set"
        echo ""
        echo "Set your project ID:"
        echo "  export BWS_PROJECT_ID='your-project-id'"
        echo ""
        echo "List projects with:"
        echo "  bws project list"
        return 1
    fi

    return 0
}

################################################################################
# Build bws command with optional server URL
################################################################################
build_bws_command() {
    local cmd="bws"

    # Add server URL for self-hosted Vaultwarden
    if [ -n "$BWS_API_URL" ]; then
        cmd="$cmd --server-url $BWS_API_URL"
    fi

    # Add access token
    cmd="$cmd --access-token $BWS_ACCESS_TOKEN"

    echo "$cmd"
}

################################################################################
# Get a secret by key name
################################################################################
get_secret_by_key() {
    local secret_key="$1"
    local bws_cmd=$(build_bws_command)

    # List secrets and find by key
    local secret_json=$($bws_cmd secret list 2>/dev/null | jq -r ".[] | select(.key == \"$secret_key\")")

    if [ -z "$secret_json" ]; then
        echo ""
        return 1
    fi

    # Extract value
    echo "$secret_json" | jq -r '.value'
}

################################################################################
# Get a secret by ID
################################################################################
get_secret_by_id() {
    local secret_id="$1"
    local bws_cmd=$(build_bws_command)

    # Get secret by ID
    local secret_value=$($bws_cmd secret get "$secret_id" 2>/dev/null | jq -r '.value')

    if [ -z "$secret_value" ] || [ "$secret_value" == "null" ]; then
        echo ""
        return 1
    fi

    echo "$secret_value"
}

################################################################################
# List all secrets in project
################################################################################
list_secrets() {
    local bws_cmd=$(build_bws_command)

    echo -e "${BLUE}Secrets in project $BWS_PROJECT_ID:${NC}"
    echo ""

    $bws_cmd secret list 2>/dev/null | jq -r '.[] | "  - \(.key) (ID: \(.id))"'
}

################################################################################
# Load secrets from Bitwarden
################################################################################
load_bitwarden_secrets() {
    echo ""
    echo -e "${BLUE}Loading secrets from Bitwarden Secrets Manager...${NC}"
    echo ""

    # Check prerequisites
    if ! check_bws_prerequisites; then
        return 1
    fi

    # Show connection info
    if [ -n "$BWS_API_URL" ]; then
        echo -e "${GREEN}[OK]${NC} Connecting to Vaultwarden at $BWS_API_URL"
    else
        echo -e "${GREEN}[OK]${NC} Connecting to Bitwarden cloud"
    fi

    # Get database password
    echo "Fetching oracle_db_password..."
    local db_password=$(get_secret_by_key "oracle_db_password")
    if [ -z "$db_password" ]; then
        echo -e "${RED}[ERROR]${NC} Secret 'oracle_db_password' not found"
        echo ""
        echo "Create the secret in Bitwarden Secrets Manager:"
        echo "  bws secret create oracle_db_password '<password>' $BWS_PROJECT_ID"
        return 1
    fi
    export BAW_DB_PASSWORD="$db_password"
    echo -e "${GREEN}[OK]${NC} oracle_db_password retrieved"

    # Get APEX admin password
    echo "Fetching oracle_apex_admin_password..."
    local apex_password=$(get_secret_by_key "oracle_apex_admin_password")
    if [ -z "$apex_password" ]; then
        echo -e "${RED}[ERROR]${NC} Secret 'oracle_apex_admin_password' not found"
        echo ""
        echo "Create the secret in Bitwarden Secrets Manager:"
        echo "  bws secret create oracle_apex_admin_password '<password>' $BWS_PROJECT_ID"
        return 1
    fi
    export BAW_APEX_ADMIN_PASSWORD="$apex_password"
    echo -e "${GREEN}[OK]${NC} oracle_apex_admin_password retrieved"

    echo ""

    # Validate passwords
    echo "Validating retrieved passwords..."
    if ! validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"; then
        echo -e "${YELLOW}[WARN]${NC} Some passwords don't meet Oracle requirements"
        echo "Please update them in Bitwarden Secrets Manager"
        return 1
    fi

    echo -e "${GREEN}All secrets loaded and validated successfully.${NC}"
    echo ""
    return 0
}

################################################################################
# Test connection
################################################################################
test_connection() {
    echo "Testing Bitwarden Secrets Manager connection..."
    echo ""

    if ! check_bws_prerequisites; then
        return 1
    fi

    local bws_cmd=$(build_bws_command)

    if $bws_cmd secret list &> /dev/null; then
        echo -e "${GREEN}[OK]${NC} Connection successful"
        echo ""
        list_secrets
        return 0
    else
        echo -e "${RED}[ERROR]${NC} Connection failed"
        return 1
    fi
}

################################################################################
# Main
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --test)
            test_connection
            ;;
        --list)
            check_bws_prerequisites && list_secrets
            ;;
        --get)
            if [ -z "$2" ]; then
                echo "Usage: $0 --get <secret_key>"
                exit 1
            fi
            check_bws_prerequisites && get_secret_by_key "$2"
            ;;
        --load)
            load_bitwarden_secrets
            ;;
        *)
            echo "Bitwarden Secrets Manager Provider"
            echo ""
            echo "Usage:"
            echo "  $0 --test           Test connection"
            echo "  $0 --list           List all secrets"
            echo "  $0 --get <key>      Get a secret by key"
            echo "  $0 --load           Load all required secrets"
            echo ""
            echo "Environment variables:"
            echo "  BWS_ACCESS_TOKEN    Machine account access token (required)"
            echo "  BWS_PROJECT_ID      Project ID containing secrets (required)"
            echo "  BWS_API_URL         Vaultwarden URL (optional, for self-hosted)"
            ;;
    esac
fi
