#!/bin/bash
################################################################################
# Infisical Provider
# Retrieves secrets from Infisical (cloud or self-hosted)
#
# Documentation:
# - https://infisical.com/docs/cli/overview
# - https://infisical.com/docs/documentation/getting-started/introduction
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
# - INFISICAL_TOKEN: Universal Auth token or service token
# - INFISICAL_PROJECT_ID: Project containing the secrets
# - INFISICAL_ENVIRONMENT: Environment (dev, staging, prod)
# Optional:
# - INFISICAL_API_URL: For self-hosted Infisical
################################################################################

################################################################################
# Check prerequisites
################################################################################
check_infisical_prerequisites() {
    # Check if infisical CLI is installed
    if ! command -v infisical &> /dev/null; then
        echo -e "${RED}[ERROR]${NC} Infisical CLI is not installed"
        echo ""
        echo "Install with:"
        echo "  ./src/scripts/setup/setup-infisical.sh"
        echo ""
        echo "Or manually:"
        echo "  curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.deb.sh' | sudo -E bash"
        echo "  sudo apt-get update && sudo apt-get install infisical"
        return 1
    fi

    # Check for token
    if [ -z "$INFISICAL_TOKEN" ]; then
        echo -e "${RED}[ERROR]${NC} INFISICAL_TOKEN is not set"
        echo ""
        echo "Set your Universal Auth token:"
        echo "  export INFISICAL_TOKEN='your-token'"
        return 1
    fi

    # Check for project ID
    if [ -z "$INFISICAL_PROJECT_ID" ]; then
        echo -e "${RED}[ERROR]${NC} INFISICAL_PROJECT_ID is not set"
        echo ""
        echo "Set your project ID:"
        echo "  export INFISICAL_PROJECT_ID='your-project-id'"
        return 1
    fi

    # Default environment to dev
    if [ -z "$INFISICAL_ENVIRONMENT" ]; then
        export INFISICAL_ENVIRONMENT="dev"
        echo -e "${YELLOW}[INFO]${NC} Using default environment: dev"
    fi

    return 0
}

################################################################################
# Build infisical command with options
################################################################################
build_infisical_command() {
    local cmd="infisical"

    # Add domain for self-hosted
    if [ -n "$INFISICAL_API_URL" ]; then
        cmd="$cmd --domain $INFISICAL_API_URL"
    fi

    echo "$cmd"
}

################################################################################
# Get a secret by key name
################################################################################
get_secret_by_key() {
    local secret_key="$1"
    local cmd=$(build_infisical_command)

    # Get secret value
    local secret_value=$($cmd secrets get "$secret_key" \
        --token "$INFISICAL_TOKEN" \
        --projectId "$INFISICAL_PROJECT_ID" \
        --env "$INFISICAL_ENVIRONMENT" \
        --plain 2>/dev/null)

    if [ -z "$secret_value" ]; then
        echo ""
        return 1
    fi

    echo "$secret_value"
}

################################################################################
# List all secrets in project
################################################################################
list_secrets() {
    local cmd=$(build_infisical_command)

    echo -e "${BLUE}Secrets in project $INFISICAL_PROJECT_ID ($INFISICAL_ENVIRONMENT):${NC}"
    echo ""

    $cmd secrets \
        --token "$INFISICAL_TOKEN" \
        --projectId "$INFISICAL_PROJECT_ID" \
        --env "$INFISICAL_ENVIRONMENT" 2>/dev/null
}

################################################################################
# Export secrets as environment variables
################################################################################
export_secrets() {
    local cmd=$(build_infisical_command)

    # Use infisical export to get key=value pairs
    $cmd export \
        --token "$INFISICAL_TOKEN" \
        --projectId "$INFISICAL_PROJECT_ID" \
        --env "$INFISICAL_ENVIRONMENT" \
        --format=dotenv 2>/dev/null
}

################################################################################
# Load secrets from Infisical
################################################################################
load_infisical_secrets() {
    echo ""
    echo -e "${BLUE}Loading secrets from Infisical...${NC}"
    echo ""

    # Check prerequisites
    if ! check_infisical_prerequisites; then
        return 1
    fi

    # Show connection info
    if [ -n "$INFISICAL_API_URL" ]; then
        echo -e "${GREEN}[OK]${NC} Connecting to Infisical at $INFISICAL_API_URL"
    else
        echo -e "${GREEN}[OK]${NC} Connecting to Infisical cloud"
    fi
    echo -e "${BLUE}[INFO]${NC} Environment: $INFISICAL_ENVIRONMENT"

    # Get database password
    echo "Fetching oracle_db_password..."
    local db_password=$(get_secret_by_key "oracle_db_password")
    if [ -z "$db_password" ]; then
        # Try alternative naming
        db_password=$(get_secret_by_key "ORACLE_DB_PASSWORD")
    fi
    if [ -z "$db_password" ]; then
        echo -e "${RED}[ERROR]${NC} Secret 'oracle_db_password' not found"
        echo ""
        echo "Create the secret in Infisical:"
        echo "  infisical secrets set oracle_db_password='<password>' --projectId $INFISICAL_PROJECT_ID --env $INFISICAL_ENVIRONMENT"
        return 1
    fi
    export BAW_DB_PASSWORD="$db_password"
    echo -e "${GREEN}[OK]${NC} oracle_db_password retrieved"

    # Get APEX admin password
    echo "Fetching oracle_apex_admin_password..."
    local apex_password=$(get_secret_by_key "oracle_apex_admin_password")
    if [ -z "$apex_password" ]; then
        # Try alternative naming
        apex_password=$(get_secret_by_key "ORACLE_APEX_ADMIN_PASSWORD")
    fi
    if [ -z "$apex_password" ]; then
        echo -e "${RED}[ERROR]${NC} Secret 'oracle_apex_admin_password' not found"
        echo ""
        echo "Create the secret in Infisical:"
        echo "  infisical secrets set oracle_apex_admin_password='<password>' --projectId $INFISICAL_PROJECT_ID --env $INFISICAL_ENVIRONMENT"
        return 1
    fi
    export BAW_APEX_ADMIN_PASSWORD="$apex_password"
    echo -e "${GREEN}[OK]${NC} oracle_apex_admin_password retrieved"

    echo ""

    # Validate passwords
    echo "Validating retrieved passwords..."
    if ! validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"; then
        echo -e "${YELLOW}[WARN]${NC} Some passwords don't meet Oracle requirements"
        echo "Please update them in Infisical"
        return 1
    fi

    echo -e "${GREEN}All secrets loaded and validated successfully.${NC}"
    echo ""
    return 0
}

################################################################################
# Run command with secrets injected
################################################################################
run_with_secrets() {
    local cmd=$(build_infisical_command)

    $cmd run \
        --token "$INFISICAL_TOKEN" \
        --projectId "$INFISICAL_PROJECT_ID" \
        --env "$INFISICAL_ENVIRONMENT" \
        -- "$@"
}

################################################################################
# Test connection
################################################################################
test_connection() {
    echo "Testing Infisical connection..."
    echo ""

    if ! check_infisical_prerequisites; then
        return 1
    fi

    local cmd=$(build_infisical_command)

    if $cmd secrets \
        --token "$INFISICAL_TOKEN" \
        --projectId "$INFISICAL_PROJECT_ID" \
        --env "$INFISICAL_ENVIRONMENT" &> /dev/null; then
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
            check_infisical_prerequisites && list_secrets
            ;;
        --get)
            if [ -z "$2" ]; then
                echo "Usage: $0 --get <secret_key>"
                exit 1
            fi
            check_infisical_prerequisites && get_secret_by_key "$2"
            ;;
        --export)
            check_infisical_prerequisites && export_secrets
            ;;
        --load)
            load_infisical_secrets
            ;;
        --run)
            shift
            check_infisical_prerequisites && run_with_secrets "$@"
            ;;
        *)
            echo "Infisical Secrets Provider"
            echo ""
            echo "Usage:"
            echo "  $0 --test               Test connection"
            echo "  $0 --list               List all secrets"
            echo "  $0 --get <key>          Get a secret by key"
            echo "  $0 --export             Export as dotenv format"
            echo "  $0 --load               Load all required secrets"
            echo "  $0 --run <command>      Run command with secrets"
            echo ""
            echo "Environment variables:"
            echo "  INFISICAL_TOKEN         Universal Auth token (required)"
            echo "  INFISICAL_PROJECT_ID    Project ID (required)"
            echo "  INFISICAL_ENVIRONMENT   Environment: dev/staging/prod (default: dev)"
            echo "  INFISICAL_API_URL       Self-hosted URL (optional)"
            ;;
    esac
fi
