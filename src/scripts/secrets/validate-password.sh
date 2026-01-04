#!/bin/bash
################################################################################
# Oracle Password Validation
# Validates passwords against Oracle security requirements
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors if available
if [ -f "$SCRIPT_DIR/../backbone/utils/colors.sh" ]; then
    source "$SCRIPT_DIR/../backbone/utils/colors.sh"
else
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    NC='\033[0m'
fi

################################################################################
# Oracle Password Requirements:
# - Minimum 12 characters
# - At least 1 uppercase letter (A-Z)
# - At least 1 lowercase letter (a-z)
# - At least 1 number (0-9)
# - At least 1 special character (!@#$%^&*()_+=-)
################################################################################

validate_oracle_password() {
    local password="$1"
    local field_name="${2:-Password}"
    local errors=()

    # Length check (minimum 12 characters)
    if [ ${#password} -lt 12 ]; then
        errors+=("must be at least 12 characters (currently ${#password})")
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

    # Special character check
    if ! echo "$password" | grep -q '[!@#$%^&*()_+=-]'; then
        errors+=("must contain at least one special character (!@#\$%^&*()_+=-)")
    fi

    # Check for common weak patterns
    local lower_password=$(echo "$password" | tr '[:upper:]' '[:lower:]')
    local weak_patterns=("password" "oracle" "admin" "123456" "qwerty" "welcome")
    for pattern in "${weak_patterns[@]}"; do
        if [[ "$lower_password" == *"$pattern"* ]]; then
            errors+=("should not contain common weak patterns like '$pattern'")
        fi
    done

    # Warn about XML special characters (will be auto-escaped but good to know)
    local xml_chars_found=""
    [[ "$password" == *"&"* ]] && xml_chars_found="${xml_chars_found}&"
    [[ "$password" == *"<"* ]] && xml_chars_found="${xml_chars_found}<"
    [[ "$password" == *">"* ]] && xml_chars_found="${xml_chars_found}>"
    [[ "$password" == *'"'* ]] && xml_chars_found="${xml_chars_found}\""
    [[ "$password" == *"'"* ]] && xml_chars_found="${xml_chars_found}'"

    if [ -n "$xml_chars_found" ]; then
        echo -e "${YELLOW}[NOTE]${NC} $field_name contains XML special characters: $xml_chars_found"
        echo -e "       These will be automatically escaped in ORDS configuration."
    fi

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

# Show password requirements
show_password_requirements() {
    echo ""
    echo "Oracle Password Requirements:"
    echo "  - Minimum 12 characters"
    echo "  - At least 1 uppercase letter (A-Z)"
    echo "  - At least 1 lowercase letter (a-z)"
    echo "  - At least 1 number (0-9)"
    echo "  - At least 1 special character (!@#\$%^&*()_+=-)"
    echo ""
}

# Generate a random password meeting Oracle requirements
generate_oracle_password() {
    local length="${1:-16}"

    # Ensure minimum length
    if [ "$length" -lt 12 ]; then
        length=12
    fi

    # Generate password with required character types
    local upper=$(cat /dev/urandom | tr -dc 'A-Z' | head -c 2)
    local lower=$(cat /dev/urandom | tr -dc 'a-z' | head -c 2)
    local number=$(cat /dev/urandom | tr -dc '0-9' | head -c 2)
    local special=$(cat /dev/urandom | tr -dc '!@#$%^&*()_+=-' | head -c 2)
    local remaining_length=$((length - 8))
    local remaining=$(cat /dev/urandom | tr -dc 'A-Za-z0-9!@#$%^&*()_+=-' | head -c $remaining_length)

    # Combine and shuffle
    local password="${upper}${lower}${number}${special}${remaining}"
    echo "$password" | fold -w1 | shuf | tr -d '\n'
}

# Validate all required passwords
validate_all_passwords() {
    local db_password="$1"
    local apex_password="$2"
    local has_errors=0

    echo "Validating passwords..."
    echo ""

    if ! validate_oracle_password "$db_password" "Database Password"; then
        has_errors=1
    else
        echo -e "${GREEN}[OK]${NC} Database Password meets requirements"
    fi

    if ! validate_oracle_password "$apex_password" "APEX Admin Password"; then
        has_errors=1
    else
        echo -e "${GREEN}[OK]${NC} APEX Admin Password meets requirements"
    fi

    echo ""
    return $has_errors
}

# If run directly, test the validation
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --generate)
            length="${2:-16}"
            echo "Generated password: $(generate_oracle_password $length)"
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
                exit 1
            fi
            ;;
        *)
            echo "Oracle Password Validation Utility"
            echo ""
            echo "Usage:"
            echo "  $0 --validate <password> [field_name]  - Validate a password"
            echo "  $0 --generate [length]                  - Generate a valid password"
            echo "  $0 --requirements                       - Show password requirements"
            echo ""
            show_password_requirements
            ;;
    esac
fi
