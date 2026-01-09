#!/bin/bash
################################################################################
# Bitwarden Secrets Manager Provider
# Retrieves secrets from Bitwarden Secrets Manager (cloud or Vaultwarden)
#
# Documentation:
# - https://bitwarden.com/help/secrets-manager-cli/
# - https://bitwarden.com/help/secrets-manager-quick-start/
#
# SECRETS SCHEMA:
# ===============
# Required:
#   oracle_db_password              - Oracle Database SYSTEM password
#   oracle_apex_admin_password      - APEX admin password
#
# Optional (passwords - fallback to db_password or apex_admin_password):
#   oracle_apex_public_user_password
#   oracle_apex_listener_password
#   oracle_apex_rest_public_user_password
#   oracle_dev_password
#   oracle_workspace_password
#   oracle_lib_password
#   oracle_lib_log_password
#
# Optional (configuration):
#   oracle_apex_admin_email         - APEX admin email
#   oracle_apex_email               - Default APEX email
#   oracle_dev_username             - Developer username (default: DEV)
#   oracle_apex_dev_email           - Developer email address
#   oracle_workspace_name           - Workspace name (default: CENTRAL)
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
    CYAN='\033[0;36m'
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
# Get a secret by key name (returns empty string if not found)
################################################################################
get_secret_by_key() {
    local secret_key="$1"
    local bws_cmd
    bws_cmd=$(build_bws_command)

    # List secrets and find by key
    local secret_json
    secret_json=$($bws_cmd secret list 2>/dev/null | jq -r ".[] | select(.key == \"$secret_key\")")

    if [ -z "$secret_json" ]; then
        echo ""
        return 1
    fi

    # Extract value
    echo "$secret_json" | jq -r '.value'
}

################################################################################
# Get optional secret with fallback
################################################################################
get_optional_secret() {
    local secret_key="$1"
    local fallback_value="$2"
    # shellcheck disable=SC2034
    local description="$3"

    local value
    value=$(get_secret_by_key "$secret_key")
    if [ -n "$value" ]; then
        echo -e "${GREEN}[OK]${NC} $secret_key"
        echo "$value"
    else
        echo -e "${YELLOW}[--]${NC} $secret_key (using fallback)"
        echo "$fallback_value"
    fi
}

################################################################################
# List all secrets in project
################################################################################
list_secrets() {
    local bws_cmd
    bws_cmd=$(build_bws_command)

    echo -e "${BLUE}Secrets in project $BWS_PROJECT_ID:${NC}"
    echo ""

    $bws_cmd secret list 2>/dev/null | jq -r '.[] | "  - \(.key)"'
}

################################################################################
# Show required secrets schema
################################################################################
show_secrets_schema() {
    echo ""
    echo -e "${BLUE}Bitwarden Secrets Schema for Oracle APEX Dev Environment${NC}"
    echo ""
    echo -e "${CYAN}REQUIRED SECRETS:${NC}"
    echo "  oracle_db_password              Oracle Database SYSTEM password"
    echo "  oracle_apex_admin_password      APEX admin password"
    echo ""
    echo -e "${CYAN}OPTIONAL PASSWORDS:${NC} (fallback to required passwords if not set)"
    echo "  oracle_apex_public_user_password     APEX_PUBLIC_USER password"
    echo "  oracle_apex_listener_password        APEX_LISTENER password"
    echo "  oracle_apex_rest_public_user_password APEX_REST_PUBLIC_USER password"
    echo "  oracle_dev_password                  Developer user password"
    echo "  oracle_workspace_password            Workspace schema password"
    echo "  oracle_lib_password                  LIB schema password"
    echo "  oracle_lib_log_password              LIB_LOG schema password"
    echo ""
    echo -e "${CYAN}OPTIONAL CONFIGURATION:${NC}"
    echo "  oracle_apex_admin_email         APEX admin email address"
    echo "  oracle_apex_email               Default APEX email"
    echo "  oracle_dev_username             Developer username (default: DEV)"
    echo "  oracle_workspace_name           Workspace name (default: CENTRAL)"
    echo ""
    echo -e "${CYAN}PASSWORD REQUIREMENTS:${NC}"
    echo "  Length:    12-30 characters (ORDS max 30)"
    echo "  Required:  uppercase, lowercase, number, special char"
    echo ""
    echo -e "${GREEN}  SAFE special characters:${NC}"
    echo "    _  (underscore)    -  (hyphen)      .  (period)"
    echo "    #  (hash)*         !  (exclamation) +  (plus)"
    echo "    =  (equals)"
    echo "    * # requires quoting in .env: ENV_VAR=\"value#hash\""
    echo ""
    echo -e "${RED}  FORBIDDEN characters (cause issues in shell/Docker/JDBC/XML):${NC}"
    echo "    \$  @  /  \\  '  \"  \`  (  )  {  }  [  ]"
    echo "    <  >  &  |  ;  *  ?  %  ^  ~  ,  :  space"
    echo ""
    echo "  See: docs/PASSWORD_REQUIREMENTS.md for full documentation"
    echo ""
}

################################################################################
# Create secrets commands helper
################################################################################
show_create_commands() {
    echo ""
    echo -e "${BLUE}Commands to create secrets in Bitwarden:${NC}"
    echo ""
    echo -e "${YELLOW}IMPORTANT: Use ONLY safe special characters: _ - . # ! + =${NC}"
    echo -e "${YELLOW}NOTE: # requires quoting in .env files${NC}"
    echo -e "${YELLOW}AVOID: \$ @ / \\ ' \" \` ( ) { } [ ] < > & | ; * ? % ^ ~ , : space${NC}"
    echo ""
    echo "# Generate compliant passwords:"
    echo "validate-password --generate 20"
    echo ""
    echo "# Required secrets (example passwords - generate your own!)"
    echo "bws secret create oracle_db_password 'SecureDb123#Pass_' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_apex_admin_password 'ApexAdmin456.Key!' \$BWS_PROJECT_ID"
    echo ""
    echo "# Optional - emails"
    echo "bws secret create oracle_apex_admin_email 'admin@example.com' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_apex_email 'apex@example.com' \$BWS_PROJECT_ID"
    echo ""
    echo "# Optional - dev workspace"
    echo "bws secret create oracle_dev_username 'DEV' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_workspace_name 'CENTRAL' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_dev_password 'DevUser789#Safe_' \$BWS_PROJECT_ID"
    echo ""
    echo "# Optional - separate passwords (if different from main passwords)"
    echo "bws secret create oracle_workspace_password 'Workspace.Pass123#' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_lib_password 'LibSchema_Pass456!' \$BWS_PROJECT_ID"
    echo "bws secret create oracle_lib_log_password 'LibLog-Pass789#' \$BWS_PROJECT_ID"
    echo ""
}

################################################################################
# Load ALL secrets from Bitwarden
################################################################################
load_bitwarden_secrets() {
    echo ""
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE} Loading secrets from Bitwarden${NC}"
    echo -e "${BLUE}========================================${NC}"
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
    echo ""

    #---------------------------------------------------------------------------
    # REQUIRED SECRETS
    #---------------------------------------------------------------------------
    echo -e "${CYAN}Loading required secrets...${NC}"

    # Database password (REQUIRED)
    local db_password
    db_password=$(get_secret_by_key "oracle_db_password")
    if [ -z "$db_password" ]; then
        echo -e "${RED}[ERROR]${NC} Required secret 'oracle_db_password' not found"
        show_create_commands
        return 1
    fi
    export BAW_DB_PASSWORD="$db_password"
    echo -e "${GREEN}[OK]${NC} oracle_db_password"

    # APEX admin password (REQUIRED)
    local apex_password
    apex_password=$(get_secret_by_key "oracle_apex_admin_password")
    if [ -z "$apex_password" ]; then
        echo -e "${RED}[ERROR]${NC} Required secret 'oracle_apex_admin_password' not found"
        show_create_commands
        return 1
    fi
    export BAW_APEX_ADMIN_PASSWORD="$apex_password"
    echo -e "${GREEN}[OK]${NC} oracle_apex_admin_password"

    #---------------------------------------------------------------------------
    # VALIDATE REQUIRED PASSWORDS
    #---------------------------------------------------------------------------
    echo ""
    echo -e "${CYAN}Validating required passwords...${NC}"
    if ! validate_all_passwords "$BAW_DB_PASSWORD" "$BAW_APEX_ADMIN_PASSWORD"; then
        echo -e "${RED}[ERROR]${NC} Required passwords don't meet Oracle requirements"
        echo "Please update them in Bitwarden Secrets Manager"
        return 1
    fi

    #---------------------------------------------------------------------------
    # OPTIONAL PASSWORDS (with fallbacks)
    #---------------------------------------------------------------------------
    echo ""
    echo -e "${CYAN}Loading optional passwords...${NC}"

    # APEX service user passwords (fallback to apex_admin_password)
    local apex_public_user_pw
    apex_public_user_pw=$(get_secret_by_key "oracle_apex_public_user_password")
    if [ -n "$apex_public_user_pw" ]; then
        export BAW_APEX_PUBLIC_USER_PASSWORD="$apex_public_user_pw"
        echo -e "${GREEN}[OK]${NC} oracle_apex_public_user_password"
    else
        export BAW_APEX_PUBLIC_USER_PASSWORD="$apex_password"
        echo -e "${YELLOW}[--]${NC} oracle_apex_public_user_password (using apex_admin_password)"
    fi

    local apex_listener_pw
    apex_listener_pw=$(get_secret_by_key "oracle_apex_listener_password")
    if [ -n "$apex_listener_pw" ]; then
        export BAW_APEX_LISTENER_PASSWORD="$apex_listener_pw"
        echo -e "${GREEN}[OK]${NC} oracle_apex_listener_password"
    else
        export BAW_APEX_LISTENER_PASSWORD="$apex_password"
        echo -e "${YELLOW}[--]${NC} oracle_apex_listener_password (using apex_admin_password)"
    fi

    local apex_rest_pw
    apex_rest_pw=$(get_secret_by_key "oracle_apex_rest_public_user_password")
    if [ -n "$apex_rest_pw" ]; then
        export BAW_APEX_REST_PUBLIC_USER_PASSWORD="$apex_rest_pw"
        echo -e "${GREEN}[OK]${NC} oracle_apex_rest_public_user_password"
    else
        export BAW_APEX_REST_PUBLIC_USER_PASSWORD="$apex_password"
        echo -e "${YELLOW}[--]${NC} oracle_apex_rest_public_user_password (using apex_admin_password)"
    fi

    # Developer/workspace passwords (fallback to db_password)
    local dev_pw
    dev_pw=$(get_secret_by_key "oracle_dev_password")
    if [ -n "$dev_pw" ]; then
        export BAW_DEV_PASSWORD="$dev_pw"
        echo -e "${GREEN}[OK]${NC} oracle_dev_password"
    else
        export BAW_DEV_PASSWORD="$db_password"
        echo -e "${YELLOW}[--]${NC} oracle_dev_password (using db_password)"
    fi

    local workspace_pw
    workspace_pw=$(get_secret_by_key "oracle_workspace_password")
    if [ -n "$workspace_pw" ]; then
        export BAW_WORKSPACE_PASSWORD="$workspace_pw"
        echo -e "${GREEN}[OK]${NC} oracle_workspace_password"
    else
        export BAW_WORKSPACE_PASSWORD="$db_password"
        echo -e "${YELLOW}[--]${NC} oracle_workspace_password (using db_password)"
    fi

    local lib_pw
    lib_pw=$(get_secret_by_key "oracle_lib_password")
    if [ -n "$lib_pw" ]; then
        export BAW_LIB_PASSWORD="$lib_pw"
        echo -e "${GREEN}[OK]${NC} oracle_lib_password"
    else
        export BAW_LIB_PASSWORD="$db_password"
        echo -e "${YELLOW}[--]${NC} oracle_lib_password (using db_password)"
    fi

    local lib_log_pw
    lib_log_pw=$(get_secret_by_key "oracle_lib_log_password")
    if [ -n "$lib_log_pw" ]; then
        export BAW_LIB_LOG_PASSWORD="$lib_log_pw"
        echo -e "${GREEN}[OK]${NC} oracle_lib_log_password"
    else
        export BAW_LIB_LOG_PASSWORD="$db_password"
        echo -e "${YELLOW}[--]${NC} oracle_lib_log_password (using db_password)"
    fi

    #---------------------------------------------------------------------------
    # OPTIONAL CONFIGURATION
    #---------------------------------------------------------------------------
    echo ""
    echo -e "${CYAN}Loading optional configuration...${NC}"

    # Email addresses
    local admin_email
    admin_email=$(get_secret_by_key "oracle_apex_admin_email")
    if [ -n "$admin_email" ]; then
        export BAW_APEX_ADMIN_EMAIL="$admin_email"
        echo -e "${GREEN}[OK]${NC} oracle_apex_admin_email: $admin_email"
    else
        echo -e "${YELLOW}[--]${NC} oracle_apex_admin_email (not set)"
    fi

    local apex_email
    apex_email=$(get_secret_by_key "oracle_apex_email")
    if [ -n "$apex_email" ]; then
        export BAW_APEX_EMAIL="$apex_email"
        echo -e "${GREEN}[OK]${NC} oracle_apex_email: $apex_email"
    else
        echo -e "${YELLOW}[--]${NC} oracle_apex_email (not set)"
    fi

    # Developer configuration
    local dev_username
    dev_username=$(get_secret_by_key "oracle_dev_username")
    if [ -n "$dev_username" ]; then
        export BAW_DEV_USERNAME="$dev_username"
        echo -e "${GREEN}[OK]${NC} oracle_dev_username: $dev_username"
    else
        echo -e "${YELLOW}[--]${NC} oracle_dev_username (default: DEV)"
    fi

    local dev_email
    dev_email=$(get_secret_by_key "oracle_apex_dev_email")
    if [ -n "$dev_email" ]; then
        export BAW_DEV_EMAIL="$dev_email"
        echo -e "${GREEN}[OK]${NC} oracle_apex_dev_email: $dev_email"
    else
        echo -e "${YELLOW}[--]${NC} oracle_apex_dev_email (not set)"
    fi

    local workspace_name
    workspace_name=$(get_secret_by_key "oracle_workspace_name")
    if [ -n "$workspace_name" ]; then
        export BAW_WORKSPACE_NAME="$workspace_name"
        export BAW_WORKSPACE_SCHEMA="$workspace_name"
        export BAW_DEV_WORKSPACE="$workspace_name"
        echo -e "${GREEN}[OK]${NC} oracle_workspace_name: $workspace_name"
    else
        echo -e "${YELLOW}[--]${NC} oracle_workspace_name (default: CENTRAL)"
    fi

    #---------------------------------------------------------------------------
    # SUMMARY
    #---------------------------------------------------------------------------
    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN} All secrets loaded successfully!${NC}"
    echo -e "${GREEN}========================================${NC}"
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

    local bws_cmd
    bws_cmd=$(build_bws_command)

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
        --schema)
            show_secrets_schema
            ;;
        --create-help)
            show_create_commands
            ;;
        *)
            echo "Bitwarden Secrets Manager Provider"
            echo ""
            echo "Usage:"
            echo "  $0 --test           Test connection"
            echo "  $0 --list           List all secrets"
            echo "  $0 --get <key>      Get a secret by key"
            echo "  $0 --load           Load all secrets"
            echo "  $0 --schema         Show required secrets schema"
            echo "  $0 --create-help    Show commands to create secrets"
            echo ""
            echo "Environment variables:"
            echo "  BWS_ACCESS_TOKEN    Machine account access token (required)"
            echo "  BWS_PROJECT_ID      Project ID containing secrets (required)"
            echo "  BWS_API_URL         Vaultwarden URL (optional, for self-hosted)"
            echo ""
            echo "Use --schema to see all available secrets"
            ;;
    esac
fi
