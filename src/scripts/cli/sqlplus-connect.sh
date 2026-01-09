#!/bin/bash

#########################################################################
#                                                                       #
#            Oracle Database SQL*Plus Connection Script                #
#                    BAW Database V1.0                         #
#                   Developed by BAW                           #
#                                                                       #
#                   Updated by baw on November 11, 2025             #
#           Enhanced SQL*Plus connection with ARM64 support            #
#                                                                       #
#########################################################################

# Get the actual script location (resolves symlinks)
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

# Source utilities from the actual script location
# shellcheck disable=SC1091
source "$SCRIPT_DIR/../backbone/utils/banner.sh"

# Colors for output
RED='\033[0;91m'
GREEN='\033[0;92m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
# shellcheck disable=SC2034
CYAN='\033[1;36m'      # Bright Cyan for labels
# shellcheck disable=SC2034
WHITE='\033[1;97m'     # Bright White for values
NC='\033[0m' # No Color

# Function to print banner (wrapper)
print_banner() {
    print_baw_banner "Database Connection (SQL*Plus)"
}

# Check architecture and SQL*Plus availability
ARCH=$(uname -m)
if [ "$ARCH" = "x86_64" ]; then
    CLIENT_TYPE="${GREEN}SQL*Plus (Native)${NC}"
    if command -v sqlplus &> /dev/null; then
        SQLPLUS_AVAILABLE=true
    else
        SQLPLUS_AVAILABLE=false
    fi
else
    CLIENT_TYPE="${YELLOW}SQLcl (SQL*Plus Fallback - ARM64)${NC}"
    SQLPLUS_AVAILABLE=true  # Available through fallback
fi

# Print the banner
print_banner

echo -e "\e[1mConnection Information:\e[0m"
echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Preparing to connect to Oracle Database"
echo ""
echo -e " \033[1;33mArchitecture:\033[0m \033[0;30m$ARCH${NC}"
echo -e " \033[1;33mClient Type:\033[0m  $CLIENT_TYPE"
echo -e " \033[1;33mHost:\033[0m         \033[0;30m$BAW_DB_HOST${NC}"
echo -e " \033[1;33mPort:\033[0m         \033[0;30m$BAW_DB_PORT${NC}"
echo -e " \033[1;33mService:\033[0m      \033[0;30m$BAW_DB_SERVICE${NC}"
echo -e " \033[1;33mUser:\033[0m         \033[0;30m$BAW_DB_USER${NC}"
echo ""

# Check required environment variables
if [[ -z "$BAW_DB_HOST" || -z "$BAW_DB_PORT" || -z "$BAW_DB_SERVICE" || -z "$BAW_DB_USER" || -z "$BAW_DB_PASS" ]]; then
  echo -e "${RED}✗ Error: Missing required environment variables${NC}"
  echo ""
  echo "Please ensure the following are set:"
  echo "  - BAW_DB_HOST"
  echo "  - BAW_DB_PORT"
  echo "  - BAW_DB_SERVICE"
  echo "  - BAW_DB_USER"
  echo "  - BAW_DB_PASS"
  echo ""
  exit 1
fi

# URL encode password for connection string
escape_url_password() {
    local password="$1"
    local escaped=""
    local i char
    for ((i=0; i<${#password}; i++)); do
        char="${password:i:1}"
        case "$char" in
            '%') escaped+="%25" ;; '@') escaped+="%40" ;; '/') escaped+="%2F" ;;
            '?') escaped+="%3F" ;; '#') escaped+="%23" ;; '&') escaped+="%26" ;;
            '=') escaped+="%3D" ;; '+') escaped+="%2B" ;; ' ') escaped+="%20" ;;
            '(') escaped+="%28" ;; ')') escaped+="%29" ;; '*') escaped+="%2A" ;;
            '!') escaped+="%21" ;; '^') escaped+="%5E" ;; '$') escaped+="%24" ;;
            "'") escaped+="%27" ;; '"') escaped+="%22" ;; '`') escaped+="%60" ;;
            '\') escaped+="%5C" ;; '<') escaped+="%3C" ;; '>') escaped+="%3E" ;;
            *) escaped+="$char" ;;
        esac
    done
    echo "$escaped"
}
CONN_DB_PASS=$(escape_url_password "$BAW_DB_PASS")

# Check if SQL*Plus (or fallback) is available
if [[ "$SQLPLUS_AVAILABLE" != true ]]; then
    echo -e "${RED}✗ Error: SQL*Plus is not available on this system${NC}"
    echo ""
    echo "Please ensure Oracle Client is properly installed."
    echo ""
    exit 1
fi

echo -e "${YELLOW}⏳ Connecting to database...${NC}"
echo ""

if [[ "$ARCH" = "x86_64" ]] && [[ -f "/opt/oracle/instantclient/sqlplus" ]]; then
    # Use native SQL*Plus on x86_64
    /opt/oracle/instantclient/sqlplus "$BAW_DB_USER/$CONN_DB_PASS@//$BAW_DB_HOST:$BAW_DB_PORT/$BAW_DB_SERVICE" || {
        echo ""
        echo -e "${RED}✗ Connection Failed${NC}"
        echo ""
        echo "Troubleshooting steps:"
        echo "  1. Check if database container is running: docker ps"
        echo "  2. Check database logs: docker logs baw-oracle"
        echo "  3. Verify database is accessible: docker exec baw-server ping $BAW_DB_HOST"
        echo "  4. Verify credentials and service name"
        echo ""
        exit 2
    }
else
    # Use SQLcl as fallback on ARM64 or when SQL*Plus is not available
    echo -e "${YELLOW}Using SQLcl as fallback...${NC}"
    sql "$BAW_DB_USER/$CONN_DB_PASS@//$BAW_DB_HOST:$BAW_DB_PORT/$BAW_DB_SERVICE" || {
        echo ""
        echo -e "${RED}✗ Connection Failed${NC}"
        echo ""
        echo "Troubleshooting steps:"
        echo "  1. Check if database container is running: docker ps"
        echo "  2. Check database logs: docker logs baw-oracle"
        echo "  3. Verify database is accessible: docker exec baw-server ping $BAW_DB_HOST"
        echo "  4. Verify credentials and service name"
        echo ""
        exit 2
    }
fi