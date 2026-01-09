#!/bin/bash
# Build System - Configuration loader
# Loads YAML profiles and merges with defaults

_CONFIG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$(dirname "$_CONFIG_DIR")"
source "$_CONFIG_DIR/logging.sh"

# Check if yq is available, fallback to basic parsing
has_yq() {
    command -v yq &> /dev/null
}

# Simple YAML value getter (works without yq for basic cases)
# Usage: yaml_get "file.yaml" "key.subkey"
yaml_get() {
    local file="$1"
    local key="$2"

    if has_yq; then
        yq -r ".$key // empty" "$file" 2>/dev/null
    else
        # Basic fallback: works for simple key: value pairs
        local search_key="${key##*.}"
        grep -E "^\s*${search_key}:" "$file" 2>/dev/null | head -1 | sed 's/.*:\s*//' | tr -d '"' | tr -d "'"
    fi
}

# Load defaults
load_defaults() {
    local defaults_file="$BUILD_DIR/config/defaults.yaml"

    if [ -f "$defaults_file" ]; then
        # Export default values from YAML
        export DEFAULT_OL_VERSION=$(yaml_get "$defaults_file" "server.ol_version")
        export DEFAULT_JAVA_VERSION=$(yaml_get "$defaults_file" "server.java_version")
        export DEFAULT_DB_VERSION=$(yaml_get "$defaults_file" "database.version")
        export DEFAULT_DB_EDITION=$(yaml_get "$defaults_file" "database.edition")
        export DEFAULT_DB_SOURCE=$(yaml_get "$defaults_file" "database.source")
        export DEFAULT_DB_SID=$(yaml_get "$defaults_file" "database.sid")
        export DEFAULT_DB_SERVICE=$(yaml_get "$defaults_file" "database.service")
        export DEFAULT_ORDS_MODE=$(yaml_get "$defaults_file" "server.ords_mode")
        export DEFAULT_TOMCAT_VERSION=$(yaml_get "$defaults_file" "server.tomcat_version")
        export DEFAULT_SSL_TYPE=$(yaml_get "$defaults_file" "ssl.type")
        export DEFAULT_SSL_HOSTNAME=$(yaml_get "$defaults_file" "ssl.hostname")
        export DEFAULT_PROXY_TYPE=$(yaml_get "$defaults_file" "proxy.type")
        export DEFAULT_PROXY_HTTP_PORT=$(yaml_get "$defaults_file" "proxy.http_port")
        export DEFAULT_PROXY_HTTPS_PORT=$(yaml_get "$defaults_file" "proxy.https_port")
        export DEFAULT_PROXY_ADMIN_PORT=$(yaml_get "$defaults_file" "proxy.admin_port")
        export DEFAULT_SECRETS_PROVIDER=$(yaml_get "$defaults_file" "secrets.provider")
        export DEFAULT_MCP_ENABLED=$(yaml_get "$defaults_file" "mcp.enabled")
        export DEFAULT_MCP_PORT=$(yaml_get "$defaults_file" "mcp.port")
        export DEFAULT_DB_CPU_LIMIT=$(yaml_get "$defaults_file" "resources.database.cpu")
        export DEFAULT_DB_MEMORY_LIMIT=$(yaml_get "$defaults_file" "resources.database.memory")
        export DEFAULT_SERVER_CPU_LIMIT=$(yaml_get "$defaults_file" "resources.server.cpu")
        export DEFAULT_SERVER_MEMORY_LIMIT=$(yaml_get "$defaults_file" "resources.server.memory")
        export DEFAULT_TIMEZONE=$(yaml_get "$defaults_file" "regional.timezone")
    fi

    # Set fallback defaults if YAML parsing failed or file doesn't exist
    : "${DEFAULT_OL_VERSION:=10}"
    : "${DEFAULT_JAVA_VERSION:=21}"
    : "${DEFAULT_DB_VERSION:=26ai}"
    : "${DEFAULT_DB_EDITION:=free}"
    : "${DEFAULT_DB_SOURCE:=registry}"
    : "${DEFAULT_DB_SID:=FREE}"
    : "${DEFAULT_DB_SERVICE:=FREEPDB1}"
    : "${DEFAULT_ORDS_MODE:=tomcat}"
    : "${DEFAULT_TOMCAT_VERSION:=9.0.113}"
    : "${DEFAULT_SSL_TYPE:=self-signed}"
    : "${DEFAULT_SSL_HOSTNAME:=localhost}"
    : "${DEFAULT_PROXY_TYPE:=traefik}"
    : "${DEFAULT_PROXY_HTTP_PORT:=80}"
    : "${DEFAULT_PROXY_HTTPS_PORT:=443}"
    : "${DEFAULT_PROXY_ADMIN_PORT:=8080}"
    : "${DEFAULT_SECRETS_PROVIDER:=env}"
    : "${DEFAULT_MCP_ENABLED:=true}"
    : "${DEFAULT_MCP_PORT:=3001}"
    : "${DEFAULT_DB_CPU_LIMIT:=2}"
    : "${DEFAULT_DB_MEMORY_LIMIT:=4g}"
    : "${DEFAULT_SERVER_CPU_LIMIT:=3.0}"
    : "${DEFAULT_SERVER_MEMORY_LIMIT:=4g}"
    : "${DEFAULT_TIMEZONE:=Europe/Budapest}"
}

# Load profile
# Note: CLI arguments have priority over profile values
load_profile() {
    local profile_name="$1"
    local profile_file="$BUILD_DIR/profiles/${profile_name}.yaml"

    if [ ! -f "$profile_file" ]; then
        log_warn "Profile '$profile_name' not found, using defaults"
        return 1
    fi

    log_info "Loading profile: $profile_name"

    # Load profile values (only if NOT already set by CLI)
    local ol_version=$(yaml_get "$profile_file" "server.ol_version")
    local java_version=$(yaml_get "$profile_file" "server.java_version")
    local db_version=$(yaml_get "$profile_file" "database.version")
    local db_edition=$(yaml_get "$profile_file" "database.edition")
    local ords_mode=$(yaml_get "$profile_file" "server.ords_mode")
    local ssl_type=$(yaml_get "$profile_file" "ssl.provider")
    local proxy_type=$(yaml_get "$profile_file" "proxy.type")

    # Only apply profile value if CLI didn't set it (CLI > Profile > Default)
    [ -z "$OL_VERSION" ] && [ -n "$ol_version" ] && export OL_VERSION="$ol_version"
    [ -z "$JAVA_VERSION" ] && [ -n "$java_version" ] && export JAVA_VERSION="$java_version"
    [ -z "$DB_VERSION" ] && [ -n "$db_version" ] && export DB_VERSION="$db_version"
    [ -z "$DB_EDITION" ] && [ -n "$db_edition" ] && export DB_EDITION="$db_edition"
    [ -z "$ORDS_MODE" ] && [ -n "$ords_mode" ] && export ORDS_MODE="$ords_mode"
    [ -z "$SSL_TYPE" ] && [ -n "$ssl_type" ] && export SSL_TYPE="$ssl_type"
    [ -z "$PROXY_TYPE" ] && [ -n "$proxy_type" ] && export PROXY_TYPE="$proxy_type"

    return 0
}

# Get effective configuration value (CLI > Profile > Default)
get_config() {
    local key="$1"
    local cli_value="$2"
    local profile_value="$3"
    local default_value="$4"

    if [ -n "$cli_value" ]; then
        echo "$cli_value"
    elif [ -n "$profile_value" ]; then
        echo "$profile_value"
    else
        echo "$default_value"
    fi
}

# Print current configuration
print_config() {
    log_header "Build Configuration"

    echo "  Database:"
    echo "    Version:    ${DB_VERSION:-$DEFAULT_DB_VERSION}"
    echo "    Edition:    ${DB_EDITION:-$DEFAULT_DB_EDITION}"
    echo "    Source:     ${DB_SOURCE:-$DEFAULT_DB_SOURCE}"
    [ -n "$DB_IMAGE" ] && echo "    Image:      $DB_IMAGE"
    echo "    SID:        ${DB_SID:-$DEFAULT_DB_SID}"
    echo "    Service:    ${DB_SERVICE:-$DEFAULT_DB_SERVICE}"
    echo ""
    echo "  Server:"
    echo "    OL Version: ${OL_VERSION:-$DEFAULT_OL_VERSION}"
    echo "    Java:       ${JAVA_VERSION:-$DEFAULT_JAVA_VERSION}"
    echo "    ORDS Mode:  ${ORDS_MODE:-$DEFAULT_ORDS_MODE}"
    [ "${ORDS_MODE:-$DEFAULT_ORDS_MODE}" = "tomcat" ] && echo "    Tomcat:     ${TOMCAT_VERSION:-$DEFAULT_TOMCAT_VERSION}"
    echo ""
    echo "  Proxy:"
    echo "    Type:       ${PROXY_TYPE:-$DEFAULT_PROXY_TYPE}"
    echo "    HTTP Port:  ${PROXY_HTTP_PORT:-$DEFAULT_PROXY_HTTP_PORT}"
    echo "    HTTPS Port: ${PROXY_HTTPS_PORT:-$DEFAULT_PROXY_HTTPS_PORT}"
    echo "    Admin Port: ${PROXY_ADMIN_PORT:-$DEFAULT_PROXY_ADMIN_PORT}"
    echo ""
    echo "  SSL:"
    echo "    Type:       ${SSL_TYPE:-$DEFAULT_SSL_TYPE}"
    echo "    Hostname:   ${SSL_HOSTNAME:-$DEFAULT_SSL_HOSTNAME}"
    [ -n "$SSL_DOMAIN" ] && echo "    Domain:     $SSL_DOMAIN"
    [ -n "$SSL_EMAIL" ] && echo "    Email:      $SSL_EMAIL"
    echo ""
    echo "  Secrets:"
    echo "    Provider:   ${SECRETS_PROVIDER:-$DEFAULT_SECRETS_PROVIDER}"
    echo ""
    echo "  MCP:"
    echo "    Enabled:    ${MCP_ENABLED:-$DEFAULT_MCP_ENABLED}"
    echo "    Port:       ${MCP_PORT:-$DEFAULT_MCP_PORT}"
    echo ""
    echo "  Resources:"
    echo "    DB CPU:     ${DB_CPU_LIMIT:-$DEFAULT_DB_CPU_LIMIT}"
    echo "    DB Memory:  ${DB_MEMORY_LIMIT:-$DEFAULT_DB_MEMORY_LIMIT}"
    echo "    Srv CPU:    ${SERVER_CPU_LIMIT:-$DEFAULT_SERVER_CPU_LIMIT}"
    echo "    Srv Memory: ${SERVER_MEMORY_LIMIT:-$DEFAULT_SERVER_MEMORY_LIMIT}"
    echo ""
    echo "  Other:"
    echo "    Timezone:   ${TIMEZONE:-$DEFAULT_TIMEZONE}"
    [ "$OFFLINE_MODE" = "true" ] && echo "    Offline:    yes"
    [ "$ENABLE_DATAGUARD" = "true" ] && echo "    DataGuard:  enabled"
    [ "$ENABLE_RMAN" = "true" ] && echo "    RMAN:       enabled"
    echo ""
}

# Initialize configuration
init_config() {
    load_defaults
}
