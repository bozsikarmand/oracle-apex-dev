#!/bin/bash
################################################################################
# Password Escaping Utilities
# Provides context-specific password escaping for Oracle APEX development
#
# PRINCIPLE: Never forbid characters - instead, escape properly for each context
#
# Functions:
#   escape_url_password()   - URL encoding for SQL*Plus/SQLcl connection strings
#   escape_sql_password()   - SQL string escaping (double single quotes)
#   escape_xml_password()   - XML entity encoding for ORDS config files
#   escape_shell_password() - Shell single-quote escaping
#   escape_env_password()   - Docker-compose .env escaping ($ -> $$)
################################################################################

################################################################################
# URL encode password for SQL*Plus/SQLcl connection strings
# IMPORTANT: % must be encoded FIRST to prevent double-encoding
################################################################################
escape_url_password() {
    local password="$1"
    local escaped=""
    local i char

    for ((i=0; i<${#password}; i++)); do
        char="${password:i:1}"
        case "$char" in
            # % MUST be first to prevent double-encoding!
            '%') escaped+="%25" ;;
            '@') escaped+="%40" ;;
            '/') escaped+="%2F" ;;
            '?') escaped+="%3F" ;;
            '#') escaped+="%23" ;;
            '&') escaped+="%26" ;;
            '=') escaped+="%3D" ;;
            '+') escaped+="%2B" ;;
            ' ') escaped+="%20" ;;
            '(') escaped+="%28" ;;
            ')') escaped+="%29" ;;
            '*') escaped+="%2A" ;;
            '!') escaped+="%21" ;;
            '^') escaped+="%5E" ;;
            '$') escaped+="%24" ;;
            "'") escaped+="%27" ;;
            '"') escaped+="%22" ;;
            '`') escaped+="%60" ;;
            '\') escaped+="%5C" ;;
            '<') escaped+="%3C" ;;
            '>') escaped+="%3E" ;;
            '[') escaped+="%5B" ;;
            ']') escaped+="%5D" ;;
            '{') escaped+="%7B" ;;
            '}') escaped+="%7D" ;;
            '|') escaped+="%7C" ;;
            ';') escaped+="%3B" ;;
            ',') escaped+="%2C" ;;
            *) escaped+="$char" ;;
        esac
    done
    echo "$escaped"
}

# Alias for backward compatibility
escape_connection_password() {
    escape_url_password "$1"
}

################################################################################
# Escape password for SQL strings (double single quotes)
# Used when embedding passwords in SQL statements
################################################################################
escape_sql_password() {
    local password="$1"
    # Replace each ' with '' for SQL string escaping
    printf '%s' "${password//\'/\'\'}"
}

################################################################################
# Escape password for XML files (ORDS configuration)
# Used when embedding passwords in pool.xml, settings.xml, etc.
################################################################################
escape_xml_password() {
    local password="$1"
    # Order matters: & must be first!
    password="${password//&/&amp;}"
    password="${password//</&lt;}"
    password="${password//>/&gt;}"
    password="${password//\"/&quot;}"
    password="${password//\'/&apos;}"
    echo "$password"
}

################################################################################
# Escape password for shell single-quoted strings
# Used when embedding passwords in shell commands
################################################################################
escape_shell_password() {
    local password="$1"
    # Replace each ' with '\'' - ends string, adds escaped quote, restarts string
    printf '%s' "${password//\'/\'\\\'\'}"
}

################################################################################
# Escape password for docker-compose .env files
# $ must be escaped as $$ to prevent variable interpolation
################################################################################
escape_env_password() {
    local password="$1"
    echo "${password//\$/\$\$}"
}

################################################################################
# Test all escape functions with a sample password
################################################################################
test_escape_functions() {
    local test_password='Test$Pass@123!<>&"'"'"'`\%#'

    echo "Testing password escaping functions"
    echo "===================================="
    echo ""
    echo "Original password: $test_password"
    echo "Length: ${#test_password} characters"
    echo ""
    echo "URL encoded:   $(escape_url_password "$test_password")"
    echo "SQL escaped:   $(escape_sql_password "$test_password")"
    echo "XML escaped:   $(escape_xml_password "$test_password")"
    echo "Shell escaped: $(escape_shell_password "$test_password")"
    echo "ENV escaped:   $(escape_env_password "$test_password")"
}

################################################################################
# Main - CLI interface for testing
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --test)
            test_escape_functions
            ;;
        --url)
            [ -z "$2" ] && { echo "Usage: $0 --url <password>"; exit 1; }
            escape_url_password "$2"
            ;;
        --sql)
            [ -z "$2" ] && { echo "Usage: $0 --sql <password>"; exit 1; }
            escape_sql_password "$2"
            ;;
        --xml)
            [ -z "$2" ] && { echo "Usage: $0 --xml <password>"; exit 1; }
            escape_xml_password "$2"
            ;;
        --shell)
            [ -z "$2" ] && { echo "Usage: $0 --shell <password>"; exit 1; }
            escape_shell_password "$2"
            ;;
        --env)
            [ -z "$2" ] && { echo "Usage: $0 --env <password>"; exit 1; }
            escape_env_password "$2"
            ;;
        *)
            echo "Password Escaping Utilities"
            echo ""
            echo "Usage:"
            echo "  $0 --test              Test all functions with sample password"
            echo "  $0 --url <password>    URL encode for connection strings"
            echo "  $0 --sql <password>    SQL escape (double single quotes)"
            echo "  $0 --xml <password>    XML entity encode"
            echo "  $0 --shell <password>  Shell single-quote escape"
            echo "  $0 --env <password>    .env file escape (\$ -> \$\$)"
            echo ""
            echo "In scripts, source this file and call functions directly:"
            echo "  source password-escape.sh"
            echo "  escaped=\$(escape_url_password \"\$password\")"
            ;;
    esac
fi
