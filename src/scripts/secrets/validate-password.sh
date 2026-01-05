#!/bin/bash
################################################################################
# Oracle Password Validation
# Validates passwords against Oracle and ORDS compatibility requirements
#
# STRICT PASSWORD POLICY:
# - Length: 12-128 characters
# - Allowed characters ONLY:
#   - Uppercase letters: A-Z
#   - Lowercase letters: a-z
#   - Numbers: 0-9
#   - Safe special characters: ! # $ % ^ * ( ) _ + = - .
#
# FORBIDDEN characters (cause issues in XML, shell, SQL, URLs, or Oracle):
#   & < > " ' ` \ / | ; : , ? [ ] { } ~ @
#   NOTE: @ is forbidden because it's the separator in Oracle connection strings
#
# This ensures passwords work correctly in:
# - Oracle Database
# - ORDS XML configuration files
# - Shell scripts
# - SQL*Plus connections
# - Environment variables
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors if available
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
# Character sets
################################################################################
# Safe special characters that work everywhere
# NOTE: @ is FORBIDDEN because it's used in Oracle connection strings (user/pass@host)
SAFE_SPECIAL='!#$%^*()_+=-.'
# All allowed characters
ALLOWED_CHARS='A-Za-z0-9!#$%^*()_+=\-.'
# Forbidden characters (XML, shell, SQL, URL, Oracle connection string problematic)
FORBIDDEN_CHARS='&<>"'"'"'`\/|;:,?[]{}~@'

################################################################################
# Password length limits
################################################################################
MIN_LENGTH=12
MAX_LENGTH=128

################################################################################
# Validate password against strict requirements
################################################################################
validate_oracle_password() {
    local password="$1"
    local field_name="${2:-Password}"
    local errors=()
    local len=${#password}

    # Length check
    if [ $len -lt $MIN_LENGTH ]; then
        errors+=("must be at least $MIN_LENGTH characters (currently $len)")
    fi
    if [ $len -gt $MAX_LENGTH ]; then
        errors+=("must be at most $MAX_LENGTH characters (currently $len)")
    fi

    # Check for forbidden characters
    local forbidden_found=""
    [[ "$password" == *'&'* ]] && forbidden_found="${forbidden_found} &"
    [[ "$password" == *'<'* ]] && forbidden_found="${forbidden_found} <"
    [[ "$password" == *'>'* ]] && forbidden_found="${forbidden_found} >"
    [[ "$password" == *'"'* ]] && forbidden_found="${forbidden_found} \""
    [[ "$password" == *"'"* ]] && forbidden_found="${forbidden_found} '"
    [[ "$password" == *'`'* ]] && forbidden_found="${forbidden_found} \`"
    [[ "$password" == *'\'* ]] && forbidden_found="${forbidden_found} \\"
    [[ "$password" == *'/'* ]] && forbidden_found="${forbidden_found} /"
    [[ "$password" == *'|'* ]] && forbidden_found="${forbidden_found} |"
    [[ "$password" == *';'* ]] && forbidden_found="${forbidden_found} ;"
    [[ "$password" == *':'* ]] && forbidden_found="${forbidden_found} :"
    [[ "$password" == *','* ]] && forbidden_found="${forbidden_found} ,"
    [[ "$password" == *'?'* ]] && forbidden_found="${forbidden_found} ?"
    [[ "$password" == *'['* ]] && forbidden_found="${forbidden_found} ["
    [[ "$password" == *']'* ]] && forbidden_found="${forbidden_found} ]"
    [[ "$password" == *'{'* ]] && forbidden_found="${forbidden_found} {"
    [[ "$password" == *'}'* ]] && forbidden_found="${forbidden_found} }"
    [[ "$password" == *'~'* ]] && forbidden_found="${forbidden_found} ~"
    [[ "$password" == *'@'* ]] && forbidden_found="${forbidden_found} @"

    if [ -n "$forbidden_found" ]; then
        errors+=("contains FORBIDDEN characters:$forbidden_found")
        errors+=("These characters cause issues in XML/shell/SQL/URLs")
    fi

    # Uppercase check
    if ! echo "$password" | grep -q '[A-Z]'; then
        errors+=("must contain at least one uppercase letter (A-Z)")
    fi

    # Lowercase check
    if ! echo "$password" | grep -q '[a-z]'; then
        errors+=("must contain at least one lowercase letter (a-z)")
    fi

    # Number check
    if ! echo "$password" | grep -q '[0-9]'; then
        errors+=("must contain at least one number (0-9)")
    fi

    # Special character check (safe ones only)
    if ! echo "$password" | grep -q '[!#$%^*()_+=-]'; then
        errors+=("must contain at least one special character (!#\$%^*()_+=-)")
    fi

    # Check for common weak patterns
    local lower_password=$(echo "$password" | tr '[:upper:]' '[:lower:]')
    local weak_patterns=("password" "oracle" "admin" "123456" "qwerty" "welcome" "letmein" "monkey" "dragon")
    for pattern in "${weak_patterns[@]}"; do
        if [[ "$lower_password" == *"$pattern"* ]]; then
            errors+=("contains common weak pattern: '$pattern'")
        fi
    done

    # Return errors if any
    if [ ${#errors[@]} -gt 0 ]; then
        echo -e "${RED}[ERROR]${NC} $field_name validation failed:"
        for error in "${errors[@]}"; do
            echo -e "  - $error"
        done
        return 1
    fi

    return 0
}

################################################################################
# Show password requirements
################################################################################
show_password_requirements() {
    echo ""
    echo -e "${BLUE}Password Requirements:${NC}"
    echo ""
    echo "  Length:    $MIN_LENGTH - $MAX_LENGTH characters"
    echo ""
    echo "  Required:"
    echo "    - At least 1 uppercase letter (A-Z)"
    echo "    - At least 1 lowercase letter (a-z)"
    echo "    - At least 1 number (0-9)"
    echo "    - At least 1 special character from: ! # \$ % ^ * ( ) _ + = -"
    echo ""
    echo "  Allowed characters:"
    echo "    - Letters: A-Z a-z"
    echo "    - Numbers: 0-9"
    echo "    - Special: ! # \$ % ^ * ( ) _ + = - ."
    echo ""
    echo -e "  ${RED}FORBIDDEN characters:${NC}"
    echo "    & < > \" ' \` \\ / | ; : , ? [ ] { } ~ @"
    echo "    (@ breaks Oracle connection strings, others cause XML/shell/SQL issues)"
    echo ""
}

################################################################################
# Generate a random password meeting all requirements
# Uses only safe characters that work everywhere
################################################################################
generate_oracle_password() {
    local length="${1:-16}"

    # Enforce length limits
    if [ "$length" -lt $MIN_LENGTH ]; then
        length=$MIN_LENGTH
    fi
    if [ "$length" -gt $MAX_LENGTH ]; then
        length=$MAX_LENGTH
    fi

    # Character sets (safe only - no problematic chars)
    local upper='ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    local lower='abcdefghijklmnopqrstuvwxyz'
    local digits='0123456789'
    local special='!#$%^*()_+=-'
    local all="${upper}${lower}${digits}${special}"

    # Ensure at least one of each required type
    local p_upper=$(echo "$upper" | fold -w1 | shuf | head -c1)
    local p_lower=$(echo "$lower" | fold -w1 | shuf | head -c1)
    local p_digit=$(echo "$digits" | fold -w1 | shuf | head -c1)
    local p_special=$(echo "$special" | fold -w1 | shuf | head -c1)

    # Fill remaining with random safe characters
    local remaining_length=$((length - 4))
    local p_remaining=$(cat /dev/urandom | tr -dc "$all" | head -c $remaining_length)

    # Combine and shuffle
    local password="${p_upper}${p_lower}${p_digit}${p_special}${p_remaining}"
    echo "$password" | fold -w1 | shuf | tr -d '\n'
}

################################################################################
# Validate all required passwords
################################################################################
validate_all_passwords() {
    local db_password="$1"
    local apex_password="$2"
    local has_errors=0

    echo "Validating passwords..."
    echo ""

    if ! validate_oracle_password "$db_password" "Database Password"; then
        has_errors=1
    else
        echo -e "${GREEN}[OK]${NC} Database Password meets all requirements"
    fi

    if ! validate_oracle_password "$apex_password" "APEX Admin Password"; then
        has_errors=1
    else
        echo -e "${GREEN}[OK]${NC} APEX Admin Password meets all requirements"
    fi

    echo ""
    return $has_errors
}

################################################################################
# Main - CLI interface
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --generate)
            length="${2:-16}"
            generated=$(generate_oracle_password $length)
            echo "Generated password: $generated"
            echo ""
            echo "Validating..."
            validate_oracle_password "$generated" "Generated Password"
            ;;
        --requirements)
            show_password_requirements
            ;;
        --validate)
            if [ -z "$2" ]; then
                echo "Usage: $0 --validate <password> [field_name]"
                exit 1
            fi
            if validate_oracle_password "$2" "${3:-Password}"; then
                echo -e "${GREEN}[OK]${NC} Password meets all requirements"
                exit 0
            else
                echo ""
                show_password_requirements
                exit 1
            fi
            ;;
        *)
            echo "Oracle Password Validation Utility"
            echo ""
            echo "Usage:"
            echo "  $0 --validate <password> [field_name]  - Validate a password"
            echo "  $0 --generate [length]                  - Generate a valid password"
            echo "  $0 --requirements                       - Show requirements"
            echo ""
            show_password_requirements
            ;;
    esac
fi
