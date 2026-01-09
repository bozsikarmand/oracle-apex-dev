#!/bin/bash
################################################################################
# Manual/Interactive Password Provider
# Prompts user for passwords with Oracle validation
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
    # shellcheck disable=SC2034
    CYAN='\033[0;36m'
    # shellcheck disable=SC2034
    BOLD='\033[1m'
    NC='\033[0m'
fi

################################################################################
# Validate variable name to prevent injection
# Only allows alphanumeric and underscore, must start with letter or underscore
################################################################################
is_valid_var_name() {
    local name="$1"
    [[ "$name" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]
}

################################################################################
# Prompt for a single password with validation and confirmation
################################################################################
prompt_password() {
    local var_name="$1"
    local prompt_text="$2"
    local password=""
    local password_confirm=""

    # Security: Validate variable name to prevent injection
    if ! is_valid_var_name "$var_name"; then
        echo -e "${RED}[ERROR]${NC} Invalid variable name: $var_name"
        return 1
    fi

    echo ""
    echo -e "${BLUE}$prompt_text${NC}"

    while true; do
        # Read password (hidden)
        read -r -s -p "Enter password: " password
        echo ""

        # Validate password
        if ! validate_oracle_password "$password" "$prompt_text"; then
            echo ""
            echo -e "${YELLOW}Please try again with a valid password.${NC}"
            continue
        fi

        # Confirm password
        read -r -s -p "Confirm password: " password_confirm
        echo ""

        if [ "$password" != "$password_confirm" ]; then
            echo -e "${RED}[ERROR]${NC} Passwords do not match. Please try again."
            continue
        fi

        break
    done

    # Export the password safely using printf and declare
    # This avoids eval and prevents shell injection
    printf -v "$var_name" '%s' "$password"
    # shellcheck disable=SC2163
    export "$var_name"
    echo -e "${GREEN}[OK]${NC} $prompt_text set successfully"
}

################################################################################
# Collect all required passwords
################################################################################
collect_all_passwords() {
    echo ""
    echo -e "${BOLD}========================================"
    echo -e " Interactive Password Setup"
    echo -e "========================================${NC}"

    show_password_requirements

    # Database password
    prompt_password "BAW_DB_PASSWORD" "Oracle Database SYS Password"

    # APEX Admin password
    prompt_password "BAW_APEX_ADMIN_PASSWORD" "APEX Admin Password"

    echo ""
    echo -e "${GREEN}All passwords collected successfully.${NC}"
    echo ""
}

################################################################################
# Validate existing environment passwords
################################################################################
validate_env_passwords() {
    local has_errors=0

    echo "Validating existing passwords..."
    echo ""

    if [ -n "$BAW_DB_PASSWORD" ]; then
        if ! validate_oracle_password "$BAW_DB_PASSWORD" "Database Password"; then
            has_errors=1
        else
            echo -e "${GREEN}[OK]${NC} Database Password meets requirements"
        fi
    else
        echo -e "${RED}[ERROR]${NC} BAW_DB_PASSWORD not set"
        has_errors=1
    fi

    if [ -n "$BAW_APEX_ADMIN_PASSWORD" ]; then
        if ! validate_oracle_password "$BAW_APEX_ADMIN_PASSWORD" "APEX Admin Password"; then
            has_errors=1
        else
            echo -e "${GREEN}[OK]${NC} APEX Admin Password meets requirements"
        fi
    else
        echo -e "${RED}[ERROR]${NC} BAW_APEX_ADMIN_PASSWORD not set"
        has_errors=1
    fi

    echo ""
    return $has_errors
}

################################################################################
# Main function for manual provider
################################################################################
load_manual_secrets() {
    collect_all_passwords
}

################################################################################
# Run if executed directly
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    collect_all_passwords

    echo "Passwords have been set in the current shell session."
    echo ""
    echo "To verify, run:"
    echo "  echo \$BAW_DB_PASSWORD | wc -c"
    echo "  echo \$BAW_APEX_ADMIN_PASSWORD | wc -c"
fi
