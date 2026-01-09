#!/bin/bash

# Get the actual script location (resolves symlinks)
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

# Source utilities from the actual script location
source "$SCRIPT_DIR/../../backbone/utils/banner.sh"

# Colors for output
RED='\033[0;91m'      # Dark Red (Bright Red)
GREEN='\033[0;92m'    # Dark Green (Bright Green)
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
# shellcheck disable=SC2034
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Health check configuration (HTTPS only)
SERVER_URL="https://localhost:3000/health"
TIMEOUT=10
MAX_RETRIES=3
CHECK_INTERVAL=2

# Function to print banner (wrapper)
print_banner() {
    print_baw_banner "Health Check!"
}

# Function to check server HTTPS health
check_server_health() {
    echo -e "\e[1mServer Health:\e[0m"
    echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Check server connectivity and response"
    # echo -e " - Testing connection to management server"
    # echo -e " - Validating server response"

    local attempt=1
    while [ $attempt -le $MAX_RETRIES ]; do
        echo -e " - Checking server health (attempt $attempt/$MAX_RETRIES)..."

        local response
        # Use -k flag to accept self-signed certificates
        response=$(curl -sk -o /dev/null -w "%{http_code}" --connect-timeout $TIMEOUT "$SERVER_URL" 2>/dev/null)
        local curl_exit_code=$?

        if [ $curl_exit_code -eq 0 ] && [ "$response" -eq 200 ]; then
            echo -e " - Server HTTPS Health: ${GREEN}✓ OK${NC} (Status: $response)"
            return 0
        else
            echo -e " - Server HTTPS Health: ${YELLOW}⚠ FAILED${NC} (Status: $response, Exit Code: $curl_exit_code)"
            if [ $attempt -lt $MAX_RETRIES ]; then
                echo -e "   - Retrying in $CHECK_INTERVAL seconds..."
                sleep $CHECK_INTERVAL
            fi
        fi
        ((attempt++))
    done

    echo -e " - Server HTTPS Health: ${RED}✗ CRITICAL${NC} - Failed after $MAX_RETRIES attempts"
    return 1
}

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

# Function to check Oracle database connectivity
check_database_health() {
    echo -e "\e[1mDatabase Connectivity:\e[0m"
    echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Check Oracle database connection and accessibility"
    # echo -e "- Validating database configuration"
    # echo -e "- Testing database port connectivity"

    # Check if environment variables are set
    if [[ -z "$BAW_DB_HOST" || -z "$BAW_DB_PORT" || -z "$BAW_DB_SERVICE" ]]; then
        echo -e " - Database Config: ${YELLOW}⚠ INCOMPLETE${NC} - Missing environment variables"
        return 1
    fi

    # echo -e " - Database: ${BAW_DB_HOST}:${BAW_DB_PORT}/${BAW_DB_SERVICE}"

    # Test database connection using a simple network check first
    local port_check
    port_check=$(timeout 5 bash -c "</dev/tcp/$BAW_DB_HOST/$BAW_DB_PORT" 2>/dev/null && echo "OK" || echo "FAILED")

    if [ "$port_check" = "OK" ]; then
        echo -e " - Database Port: ${GREEN}✓ REACHABLE${NC}"

        # Test actual database connection using SQLcl
        # URL encode the password for EZConnect format
        local conn_pass
        conn_pass=$(escape_url_password "$BAW_DB_PASS")
        local db_test
        db_test=$(timeout 10 bash -c "echo 'SELECT 1 FROM DUAL; EXIT;' | sql -S system/${conn_pass}@//${BAW_DB_HOST}:${BAW_DB_PORT}/${BAW_DB_SERVICE}" 2>/dev/null | grep -c "1" || echo "0")
        
        if [ "$db_test" -gt 0 ]; then
            echo -e " - Database Connectivity: ${GREEN}✓ OK${NC}"
            return 0
        else
            echo -e " - Database Connectivity: ${YELLOW}⚠ LIMITED${NC} - Port reachable but SQL test failed"
            return 0  # Don't fail the entire health check if port is reachable
        fi
    else
        echo -e " - Database Port: ${RED}✗ UNREACHABLE${NC}"
        return 1
    fi
}

# Function to check Oracle clients
check_oracle_clients() {
    echo -e "\e[1mOracle Clients:\e[0m"
    echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Check SQLcl and SQL*Plus client availability"
    # echo -e " - Verifying SQLcl installation and configuration"
    # echo -e " - Testing SQL*Plus connectivity tools"
    
    local sqlcl_status="FAILED"
    # shellcheck disable=SC2034
    local sqlplus_status="FAILED"
    
    # Check SQLcl
    if command -v sql &> /dev/null; then
        sqlcl_status="OK"
        echo -e " - SQLcl Client: ${GREEN}✓ OK${NC}"
    else
        echo -e " - SQLcl Client: ${RED}✗ FAILED${NC}"
    fi
    
    # Check SQL*Plus (or fallback)
    if command -v sqlplus &> /dev/null; then
        sqlplus_status="OK"
        echo -e " - SQL*Plus Client: ${GREEN}✓ OK${NC}"
    else
        echo -e " - SQL*Plus Client: ${RED}✗ FAILED${NC}"
    fi
    
    # Check architecture and client compatibility
    local arch
    arch=$(uname -m)
    echo -e " - Architecture: $arch"
    if [ "$arch" = "aarch64" ]; then
        echo -e "   ${RED}Note: Using SQLcl as SQL*Plus fallback on ARM64${NC}"
    fi
    
    if [ "$sqlcl_status" = "OK" ]; then
        return 0
    else
        return 1
    fi
}

# Function to check APEX/ORDS health
check_apex_health() {
    echo -e "\e[1mAPEX/ORDS Status:\e[0m"
    echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Check Oracle APEX and ORDS availability"

    local https_port="${BAW_HTTPS_PORT:-9443}"
    local apex_url="https://localhost:${https_port}/ords/apex"
    local ords_running=false
    local apex_accessible=false

    # Check if ORDS process is running (check HTTPS port)
    local port_check
    port_check=$(netstat -tulpn 2>/dev/null | grep ":${https_port}.*LISTEN" | grep -o "LISTEN")

    if [ "$port_check" = "LISTEN" ]; then
        ords_running=true
        local ords_pid
        ords_pid=$(netstat -tulpn 2>/dev/null | grep ":${https_port}.*LISTEN" | awk '{print $NF}' | cut -d'/' -f1)
        echo -e " - ORDS Process: ${GREEN}✓ RUNNING${NC} (PID: $ords_pid)"
    else
        echo -e " - ORDS Process: ${YELLOW}⚠ NOT RUNNING${NC}"
        echo -e "   ${CYAN}Tip: Start with 'podman exec apex-oracle-server start-apex'${NC}"
        return 1
    fi

    # Check if ORDS HTTPS port is listening
    if command -v lsof &> /dev/null; then
        if lsof -i :${https_port} > /dev/null 2>&1; then
            echo -e " - ORDS Port ${https_port}: ${GREEN}✓ LISTENING${NC} (HTTPS)"
        else
            echo -e " - ORDS Port ${https_port}: ${RED}✗ NOT LISTENING${NC}"
            return 1
        fi
    fi

    # Check APEX accessibility (use -k for self-signed cert)
    local apex_response
    apex_response=$(curl -sk -o /dev/null -w "%{http_code}" --connect-timeout 5 "$apex_url" 2>/dev/null)
    local apex_curl_exit=$?

    if [ $apex_curl_exit -eq 0 ]; then
        if [ "$apex_response" -eq 200 ] || [ "$apex_response" -eq 302 ]; then
            apex_accessible=true
            echo -e " - APEX Web Interface: ${GREEN}✓ ACCESSIBLE${NC} (HTTPS $apex_response)"
            echo -e "   ${CYAN}URL: https://localhost:${https_port}/ords/apex${NC}"
        else
            echo -e " - APEX Web Interface: ${YELLOW}⚠ UNUSUAL RESPONSE${NC} (HTTPS $apex_response)"
        fi
    else
        echo -e " - APEX Web Interface: ${RED}✗ NOT ACCESSIBLE${NC}"
        return 1
    fi

    # Check ORDS logs for errors (if log file exists)
    if [ -f "/tmp/ords.log" ]; then
        local recent_errors
        recent_errors=$(tail -50 /tmp/ords.log 2>/dev/null | grep -i "error\|exception\|failed" | wc -l)
        if [ "$recent_errors" -gt 0 ]; then
            echo -e " - ORDS Logs: ${YELLOW}⚠ $recent_errors recent error(s)${NC}"
            echo -e "   ${CYAN}Check: podman exec apex-oracle-server tail -f /tmp/ords.log${NC}"
        else
            echo -e " - ORDS Logs: ${GREEN}✓ NO RECENT ERRORS${NC}"
        fi
    fi

    # Check SQL Developer Web
    local sdw_url="https://localhost:${https_port}/ords/baw_dev/_sdw/"
    local sdw_response
    sdw_response=$(curl -sk -o /dev/null -w "%{http_code}" --connect-timeout 3 "$sdw_url" 2>/dev/null)

    if [ "$sdw_response" -eq 200 ] || [ "$sdw_response" -eq 302 ]; then
        echo -e " - SQL Developer Web: ${GREEN}✓ ACCESSIBLE${NC}"
        echo -e "   ${CYAN}URL: https://localhost:${https_port}/ords/baw_dev/_sdw/${NC}"
    else
        echo -e " - SQL Developer Web: ${YELLOW}⚠ CHECK${NC} (HTTPS $sdw_response)"
    fi

    if [ "$ords_running" = true ] && [ "$apex_accessible" = true ]; then
        return 0
    else
        return 1
    fi
}

# Function to check system resources
check_system_resources() {
    echo -e "\e[1mSystem Resources:\e[0m"
    echo -e "${BLUE}$(date '+%Y-%m-%d %H:%M:%S')${NC} Check system resource usage and process status"
    
    # Memory usage
    local memory_info
    memory_info=$(free -m 2>/dev/null || echo "Memory info unavailable")
    if [ "$memory_info" != "Memory info unavailable" ]; then
        local memory_used
        memory_used=$(echo "$memory_info" | awk 'NR==2{printf "%.1f", $3*100/$2}')
        echo -e "   - Memory Usage: ${memory_used}%"
    fi
    
    # Disk usage for the application directory
    local disk_usage
    disk_usage=$(df -h /usr/baw 2>/dev/null | awk 'NR==2{print $5}' | sed 's/%//')
    if [ -n "$disk_usage" ]; then
        if [ "$disk_usage" -lt 85 ]; then
            echo -e " - Disk Usage: ${GREEN}✓ OK${NC} (${disk_usage}%)"
        else
            echo -e " - Disk Usage: ${YELLOW}⚠ HIGH${NC} (${disk_usage}%)"
        fi
    fi
    
    # Process check - verify health-server is running
    local health_server_running=false
    if [ -d "/proc" ]; then
        for pid_dir in /proc/[0-9]*; do
            if [ -f "$pid_dir/cmdline" ]; then
                local cmdline
                cmdline=$(cat "$pid_dir/cmdline" 2>/dev/null | tr '\0' ' ')
                if echo "$cmdline" | grep -q "health-server\|nc.*-l.*3000"; then
                    health_server_running=true
                    break
                fi
            fi
        done
    fi

    if [ "$health_server_running" = true ]; then
        echo -e " - Health Server: ${GREEN}✓ RUNNING${NC}"
    else
        echo -e " - Health Server: ${YELLOW}⚠ CHECK${NC} - Health server process not found"
    fi

    return 0
}

# Function to display summary
display_summary() {
    local overall_status=$1
    echo ""
    echo -e "${NC}========================================${NC}"
    echo -e "${NC}Health Check Summary${NC}"
    echo -e "${NC}========================================${NC}"
    echo -e "${NC}Timestamp: $(date)${NC}"
    echo -e "${NC}Container: $(hostname)${NC}"
    echo -e "${NC}Environment: ${ENVIRONMENT:-development}${NC}"
    echo ""
    
    if [ $overall_status -eq 0 ]; then
        echo -e "${GREEN}Overall Status: HEALTHY ✓${NC}"
        echo ""
        echo "All systems operational! 🚀"
    else
        echo -e "${RED}Overall Status: UNHEALTHY ✗${NC}"
    fi
    echo -e "${NC}========================================${NC}"
    echo ""
}

# Main health check function
main() {
    print_banner
    
    local overall_status=0
    local component_failures=0
    
    # Run all health checks in priority order
    # 1. System Resources - Foundation layer
    check_system_resources || { overall_status=1; ((component_failures++)); }
    echo ""
    
    # 2. Database Connectivity - Core data service
    check_database_health || { overall_status=1; ((component_failures++)); }
    echo ""
    
    # 3. Oracle Clients - Database tools
    check_oracle_clients || { overall_status=1; ((component_failures++)); }
    echo ""
    
    # 4. Server Health - Application layer
    check_server_health || { overall_status=1; ((component_failures++)); }
    echo ""
    
    # 5. APEX/ORDS Status - Low-code development platform
    check_apex_health || { overall_status=1; ((component_failures++)); }
    echo ""
    
    # Display summary
    display_summary "$overall_status"
    
    # Exit with appropriate code
    if [ $overall_status -eq 0 ]; then
        echo -e "${GREEN}All systems operational! 🚀${NC}"
        exit 0
    else
        echo -e "${RED}$component_failures component(s) failing! ⚠️${NC}"
        exit 1
    fi
}

# Run the health check
main "$@"
