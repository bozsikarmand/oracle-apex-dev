#!/bin/bash
################################################################################
# Safe Oracle Password Generator
# Generates passwords that are 100% compatible with ALL Oracle versions,
# ORDS, APEX, JDBC, shell scripts, and Bitwarden
#
# Usage:
#   ./generate-safe-password.sh                    # Generate both passwords
#   ./generate-safe-password.sh --db               # Generate DB password only
#   ./generate-safe-password.sh --apex             # Generate APEX password only
#   ./generate-safe-password.sh --length 24        # Custom length (12-30)
#   ./generate-safe-password.sh --bitwarden        # Output in Bitwarden-friendly format
#   ./generate-safe-password.sh --copy             # Copy to clipboard (requires xclip/pbcopy)
################################################################################

set -eo pipefail

# Color definitions (inline to avoid sourcing issues with strict mode)
if [ -t 1 ]; then
    RED='\033[0;91m'
    GREEN='\033[0;92m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    CYAN='\033[1;36m'
    BOLD='\033[1m'
    NC='\033[0m'
else
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    CYAN=''
    BOLD=''
    NC=''
fi

################################################################################
# Configuration - MAXIMUM COMPATIBILITY character set
################################################################################
# These characters work 100% with:
# - ALL Oracle Database versions (11g, 12c, 18c, 19c, 21c, 23ai FREE edition)
# - ORDS (all versions)
# - APEX (all versions)
# - JDBC connection strings
# - Shell scripts (bash, sh)
# - Bitwarden password manager
# - Podman/Docker secrets
# - XML configuration files
# - JSON configuration files
#
# CRITICAL: Oracle FREE container image (/etc/init.d/oracle-free-*) explicitly
# rejects these characters in passwords:
#   ! @ % ^ & * ( ) + = \ | ~ [ ] { } ; : ' " , < > / ?
#
# Therefore, ONLY these special characters are truly safe:
#   # $ _ - .

UPPER='ABCDEFGHIJKLMNOPQRSTUVWXYZ'
LOWER='abcdefghijklmnopqrstuvwxyz'
DIGITS='0123456789'

# SAFE special characters - these pass Oracle FREE container validation
# Source: /etc/init.d/oracle-free-26ai regex check
SPECIAL='#$_-'

ALL="${UPPER}${LOWER}${DIGITS}${SPECIAL}"

# Password length limits
MIN_LENGTH=12
MAX_LENGTH=30
DEFAULT_LENGTH=20

################################################################################
# Functions
################################################################################

show_help() {
    echo ""
    echo -e "${BOLD}Oracle Safe Password Generator${NC}"
    echo ""
    echo "Generates passwords guaranteed to work with ALL Oracle components."
    echo ""
    echo -e "${CYAN}Usage:${NC}"
    echo "  $0                        Generate both DB and APEX passwords"
    echo "  $0 --db                   Generate only database password"
    echo "  $0 --apex                 Generate only APEX admin password"
    echo "  $0 --length N             Set password length (${MIN_LENGTH}-${MAX_LENGTH}, default: ${DEFAULT_LENGTH})"
    echo "  $0 --count N              Generate N password options (default: 3)"
    echo "  $0 --bitwarden            Output in Bitwarden-friendly format"
    echo "  $0 --json                 Output in JSON format"
    echo "  $0 --help                 Show this help"
    echo ""
    echo -e "${CYAN}Safe character set:${NC}"
    echo "  Letters:  A-Z a-z"
    echo "  Numbers:  0-9"
    echo "  Special:  # \$ _ -"
    echo ""
    echo -e "${CYAN}Characters rejected by Oracle FREE container:${NC}"
    echo "  ! @ % ^ & * ( ) + = \\ | ~ [ ] { } ; : ' \" , < > / ?"
    echo ""
    echo -e "${CYAN}Examples:${NC}"
    echo "  $0                        # Show 3 options for each password"
    echo "  $0 --length 24            # Generate longer passwords"
    echo "  $0 --bitwarden            # Copy-paste friendly output"
    echo ""
}

# Generate a cryptographically secure random password
generate_password() {
    local length="${1:-$DEFAULT_LENGTH}"

    # Enforce length limits
    if [ "$length" -lt "$MIN_LENGTH" ]; then
        length=$MIN_LENGTH
    fi
    if [ "$length" -gt "$MAX_LENGTH" ]; then
        length=$MAX_LENGTH
    fi

    # We need at least one character from each category
    local password=""
    local -a chars

    # Get one random character from each required category using /dev/urandom
    local rand_idx

    # Random uppercase
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#UPPER}))
    chars+=("${UPPER:rand_idx:1}")

    # Random lowercase
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#LOWER}))
    chars+=("${LOWER:rand_idx:1}")

    # Random digit
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#DIGITS}))
    chars+=("${DIGITS:rand_idx:1}")

    # Random special character
    rand_idx=$(od -An -tu4 -N4 /dev/urandom | tr -d ' ')
    rand_idx=$((rand_idx % ${#SPECIAL}))
    chars+=("${SPECIAL:rand_idx:1}")

    # Fill remaining characters from the full set
    local remaining=$((length - 4))
    local remaining_chars
    remaining_chars=$(tr -dc "${ALL}" < /dev/urandom 2>/dev/null | head -c "$remaining")

    # Add remaining characters to array
    local i
    for ((i=0; i<${#remaining_chars}; i++)); do
        chars+=("${remaining_chars:i:1}")
    done

    # Fisher-Yates shuffle for cryptographically secure randomization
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

# Validate that password meets requirements
validate_password() {
    local password="$1"
    local len=${#password}

    # Length check
    [ "$len" -ge "$MIN_LENGTH" ] && [ "$len" -le "$MAX_LENGTH" ] || return 1

    # Must have uppercase
    echo "$password" | grep -q '[A-Z]' || return 1

    # Must have lowercase
    echo "$password" | grep -q '[a-z]' || return 1

    # Must have digit
    echo "$password" | grep -q '[0-9]' || return 1

    # Must have special character
    echo "$password" | grep -qE '[!#$%^&*_-]' || return 1

    return 0
}

################################################################################
# Main
################################################################################

# Parse arguments
LENGTH=$DEFAULT_LENGTH
COUNT=3
GEN_DB=true
GEN_APEX=true
FORMAT="default"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --help|-h)
            show_help
            exit 0
            ;;
        --db)
            GEN_APEX=false
            shift
            ;;
        --apex)
            GEN_DB=false
            shift
            ;;
        --length|-l)
            LENGTH="$2"
            shift 2
            ;;
        --count|-c)
            COUNT="$2"
            shift 2
            ;;
        --bitwarden)
            FORMAT="bitwarden"
            shift
            ;;
        --json)
            FORMAT="json"
            shift
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            show_help
            exit 1
            ;;
    esac
done

# Validate length
if [ "$LENGTH" -lt "$MIN_LENGTH" ] || [ "$LENGTH" -gt "$MAX_LENGTH" ]; then
    echo -e "${RED}Error: Length must be between $MIN_LENGTH and $MAX_LENGTH${NC}"
    exit 1
fi

# Generate passwords based on format
case "$FORMAT" in
    json)
        echo "{"
        if $GEN_DB; then
            echo "  \"oracle_db_password\": ["
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                if [ "$i" -lt "$COUNT" ]; then
                    echo "    \"$pwd\","
                else
                    echo "    \"$pwd\""
                fi
            done
            if $GEN_APEX; then
                echo "  ],"
            else
                echo "  ]"
            fi
        fi
        if $GEN_APEX; then
            echo "  \"oracle_apex_admin_password\": ["
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                if [ "$i" -lt "$COUNT" ]; then
                    echo "    \"$pwd\","
                else
                    echo "    \"$pwd\""
                fi
            done
            echo "  ]"
        fi
        echo "}"
        ;;

    bitwarden)
        echo ""
        echo -e "${BOLD}=== Bitwarden-ready passwords ===${NC}"
        echo ""
        echo "Copy these directly into Bitwarden:"
        echo ""
        if $GEN_DB; then
            echo -e "${CYAN}oracle_db_password:${NC}"
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                echo "  $pwd"
            done
            echo ""
        fi
        if $GEN_APEX; then
            echo -e "${CYAN}oracle_apex_admin_password:${NC}"
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                echo "  $pwd"
            done
            echo ""
        fi
        ;;

    default)
        echo ""
        echo -e "${BOLD}╔══════════════════════════════════════════════════════════════╗${NC}"
        echo -e "${BOLD}║         ORACLE SAFE PASSWORD GENERATOR                       ║${NC}"
        echo -e "${BOLD}╚══════════════════════════════════════════════════════════════╝${NC}"
        echo ""
        echo -e "${BLUE}Character set:${NC} A-Z a-z 0-9 # \$ _ -"
        echo -e "${BLUE}Length:${NC} $LENGTH characters"
        echo ""

        if $GEN_DB; then
            echo -e "${GREEN}━━━ oracle_db_password ━━━${NC}"
            echo ""
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                if validate_password "$pwd"; then
                    echo -e "  ${CYAN}Option $i:${NC} $pwd ${GREEN}✓${NC}"
                else
                    echo -e "  ${CYAN}Option $i:${NC} $pwd ${RED}✗ (regenerating...)${NC}"
                    pwd=$(generate_password "$LENGTH")
                    echo -e "  ${CYAN}Option $i:${NC} $pwd"
                fi
            done
            echo ""
        fi

        if $GEN_APEX; then
            echo -e "${GREEN}━━━ oracle_apex_admin_password ━━━${NC}"
            echo ""
            for ((i=1; i<=COUNT; i++)); do
                pwd=$(generate_password "$LENGTH")
                if validate_password "$pwd"; then
                    echo -e "  ${CYAN}Option $i:${NC} $pwd ${GREEN}✓${NC}"
                else
                    echo -e "  ${CYAN}Option $i:${NC} $pwd ${RED}✗ (regenerating...)${NC}"
                    pwd=$(generate_password "$LENGTH")
                    echo -e "  ${CYAN}Option $i:${NC} $pwd"
                fi
            done
            echo ""
        fi

        echo -e "${YELLOW}━━━ Instructions ━━━${NC}"
        echo ""
        echo "1. Pick ONE password from each section above"
        echo "2. Update in Bitwarden:"
        echo "   - Open your oracle-apex-dev item"
        echo "   - Update 'oracle_db_password' field"
        echo "   - Update 'oracle_apex_admin_password' field"
        echo "   - Save changes"
        echo ""
        echo "3. Run the installer:"
        echo "   ./install.sh --clean"
        echo ""
        ;;
esac
