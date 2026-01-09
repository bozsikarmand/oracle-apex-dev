#!/bin/bash
################################################################################
# Oracle Password Validation
# Validates passwords against Oracle, ORDS, Docker, and JDBC compatibility
#
# PERMISSIVE PASSWORD POLICY:
# - Length: 12-30 characters (30 max for ORDS compatibility)
# - Must contain: uppercase, lowercase, number, special character
# - ALL printable ASCII characters are allowed!
#
# SUPPORTED CHARACTERS: A-Za-z0-9 and ALL special characters including:
#   ! @ # $ % ^ & * ( ) - _ = + [ ] { } | \ : ; " ' < > , . ? / ~ `
#
# NO FORBIDDEN CHARACTERS - everything is allowed!
#
# .env file quoting:
# - Use single quotes for passwords WITHOUT single quotes: ENV_VAR='pass$word'
# - Use double quotes for passwords WITH single quotes: ENV_VAR="pass'word"
#   (but then escape $ as \$ if present)
#
# See: docs/PASSWORD_REQUIREMENTS.md for full documentation
################################################################################

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors if available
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
# Character definitions
################################################################################
# ALL printable ASCII characters are allowed in passwords!
# No forbidden characters - use appropriate .env quoting based on content:
# - Single quotes for passwords without ': ENV_VAR='pass$word'
# - Double quotes for passwords with ': ENV_VAR="pass'word" (escape $ as \$)

################################################################################
# Password length limits
################################################################################
MIN_LENGTH=12
MAX_LENGTH=30

################################################################################
# Validate password against strict requirements
################################################################################
validate_oracle_password() {
    local password="$1"
    local field_name="${2:-Password}"
    local errors=()
    local len=${#password}

    # Length check
    if [ "$len" -lt "$MIN_LENGTH" ]; then
        errors+=("must be at least $MIN_LENGTH characters (currently $len)")
    fi
    if [ "$len" -gt "$MAX_LENGTH" ]; then
        errors+=("must be at most $MAX_LENGTH characters (currently $len)")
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

    # Special character check (any non-alphanumeric is fine)
    # ALL characters are allowed - JSON format handles everything
    if ! echo "$password" | grep -qE '[^A-Za-z0-9]'; then
        errors+=("must contain at least one special character")
    fi

    # Check for common weak patterns
    local lower_password
    lower_password=$(echo "$password" | tr '[:upper:]' '[:lower:]')
    local weak_patterns=("password" "oracle" "admin" "123456" "qwerty" "welcome" "letmein")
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
    echo "    - At least 1 special character (any non-alphanumeric)"
    echo ""
    echo -e "  ${GREEN}Allowed special characters (EVERYTHING!):${NC}"
    echo "    ! @ # \$ % ^ & * ( ) - _ = + [ ] { } | \\ : ; \" ' < > , . ? / ~ \`"
    echo "    space is also allowed"
    echo ""
    echo -e "  ${GREEN}NO forbidden characters!${NC}"
    echo "    Podman secrets handle all characters correctly."
    echo ""
    echo -e "  ${YELLOW}Example valid passwords:${NC}"
    echo "    SecurePass123#Dev_"
    echo "    MyP@ss\$word&123!"
    echo "    Has'Single\"Quotes123"
    echo ""
}

################################################################################
# Generate a random password meeting all requirements
# Uses Bitwarden-compatible special characters: !@#$%^&*
################################################################################
generate_oracle_password() {
    local length="${1:-20}"

    # Enforce length limits
    if [ "$length" -lt $MIN_LENGTH ]; then
        length=$MIN_LENGTH
    fi
    if [ "$length" -gt $MAX_LENGTH ]; then
        length=$MAX_LENGTH
    fi

    # Character sets - Bitwarden default special chars plus some extras
    # Excludes only single quote (') which breaks .env single-quoting
    local upper='ABCDEFGHIJKLMNOPQRSTUVWXYZ'
    local lower='abcdefghijklmnopqrstuvwxyz'
    local digits='0123456789'
    local special='!@#$%^&*_-=+'
    local all="${upper}${lower}${digits}${special}"

    # Get random characters using /dev/urandom
    # Pick one from each required set
    local p_upper p_lower p_digit p_special p_remaining
    local rand_idx

    # Random uppercase
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#upper}))
    p_upper="${upper:rand_idx:1}"

    # Random lowercase
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#lower}))
    p_lower="${lower:rand_idx:1}"

    # Random digit
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#digits}))
    p_digit="${digits:rand_idx:1}"

    # Random special
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#special}))
    p_special="${special:rand_idx:1}"

    # Fill remaining with random safe characters
    local remaining_length=$((length - 4))
    p_remaining=$(tr -dc "${all}" < /dev/urandom 2>/dev/null | head -c "$remaining_length")

    # Combine all characters
    local combined="${p_upper}${p_lower}${p_digit}${p_special}${p_remaining}"

    # Shuffle the combined string using array
    local -a chars
    local i
    for ((i=0; i<${#combined}; i++)); do
        chars+=("${combined:i:1}")
    done

    # Fisher-Yates shuffle
    local n=${#chars[@]}
    for ((i=n-1; i>0; i--)); do
        rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
        rand_idx=$((rand_idx % (i + 1)))
        # Swap
        local tmp="${chars[i]}"
        chars[i]="${chars[rand_idx]}"
        chars[rand_idx]="$tmp"
    done

    # Output shuffled password
    printf '%s' "${chars[@]}"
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
            length="${2:-20}"
            generated=$(generate_oracle_password "$length")
            echo "Generated password: $generated"
            echo ""
            echo "Validating..."
            if validate_oracle_password "$generated" "Generated Password"; then
                echo -e "${GREEN}[OK]${NC} Password meets all requirements"
            fi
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
            echo "  $0 --generate [length]                  - Generate a valid password (default: 20)"
            echo "  $0 --requirements                       - Show requirements"
            echo ""
            show_password_requirements
            ;;
    esac
fi
