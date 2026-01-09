#!/bin/bash

# Set default TERM if not set (prevents tput errors)
export TERM=${TERM:-xterm}

# Source utilities using absolute paths
# shellcheck disable=SC1091
source /usr/baw/scripts/backbone/utils/banner.sh
# shellcheck disable=SC1091
source /usr/baw/scripts/backbone/utils/logging.sh
# shellcheck disable=SC1091
source /usr/baw/scripts/backbone/utils/colors.sh

# Print the banner
print_baw_banner "Database Connection"

# Check if Oracle Instant Client is installed
if [ ! -d "/opt/oracle/instantclient" ] || [ -z "$(ls -A /opt/oracle/instantclient 2>/dev/null)" ]; then
  echo ""
  log_error "Oracle Instant Client not installed"
  echo -e "  • Please install Oracle Instant Client first: install-client"
  echo -e "  • Or install all Oracle components: install-all"
  echo ""
  exit 1
fi

# Check if SQLcl is installed
if [ ! -d "/opt/oracle/sqlcl" ] || [ ! -d "/opt/oracle/sqlcl/bin" ] || [ ! -f "/opt/oracle/sqlcl/bin/sql" ]; then
  echo ""
  log_error "SQLcl not installed"
  echo -e "  • Please install SQLcl: install-sqlcl"
  echo -e "  • Or install all Oracle components: install-all"
  echo ""
  exit 1
fi

echo "Connection Information:"
echo ""
echo "Host:    $BAW_DB_HOST"
echo "Port:    $BAW_DB_PORT"
echo "Service: $BAW_DB_SERVICE"
echo "User:    $BAW_DB_USER"
echo ""

# Check required environment variables
if [[ -z "$BAW_DB_HOST" || -z "$BAW_DB_PORT" || -z "$BAW_DB_SERVICE" || -z "$BAW_DB_USER" || -z "$BAW_DB_PASS" ]]; then
  echo ""
  log_error "Missing required environment variables"
  echo ""
  log_info "Missing variables (check which ones are empty):"
  [[ -z "$BAW_DB_HOST" ]] && echo "  ✗ BAW_DB_HOST" || echo "  ✓ BAW_DB_HOST = $BAW_DB_HOST"
  [[ -z "$BAW_DB_PORT" ]] && echo "  ✗ BAW_DB_PORT" || echo "  ✓ BAW_DB_PORT = $BAW_DB_PORT"
  [[ -z "$BAW_DB_SERVICE" ]] && echo "  ✗ BAW_DB_SERVICE" || echo "  ✓ BAW_DB_SERVICE = $BAW_DB_SERVICE"
  [[ -z "$BAW_DB_USER" ]] && echo "  ✗ BAW_DB_USER" || echo "  ✓ BAW_DB_USER = $BAW_DB_USER"
  [[ -z "$BAW_DB_PASS" ]] && echo "  ✗ BAW_DB_PASS" || echo "  ✓ BAW_DB_PASS = ********"
  echo ""
  log_info "If running standalone container, pass environment variables:"
  echo -e "  ${CYAN}docker run -e BAW_DB_PASS=YourPassword ... baw/oracle-sandbox:base${RESET}"
  echo ""
  log_info "Or use docker-compose which sets all variables automatically"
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

echo "Connecting to database..."
echo ""

# Connect to Oracle
sql "$BAW_DB_USER/$CONN_DB_PASS@//$BAW_DB_HOST:$BAW_DB_PORT/$BAW_DB_SERVICE" || {
  echo ""
  log_error "Connection Failed"
  echo ""
  log_info "Troubleshooting steps:"
  echo -e "  1. Check if database container is running: ${BOLD}${CYAN}docker ps${RESET}"
  echo -e "  2. Check database logs: ${BOLD}${CYAN}docker logs apex-oracle-database${RESET}"
  echo -e "  3. Verify database is accessible: ${BOLD}${CYAN}docker exec apex-oracle-server ping $BAW_DB_HOST${RESET}"
  echo "  4. Verify credentials and service name"
  echo ""
  exit 2
}