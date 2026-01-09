#!/bin/bash
# Build System - Validation utilities

_VALIDATE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUILD_DIR="$(dirname "$_VALIDATE_DIR")"
source "$_VALIDATE_DIR/logging.sh"

# Valid values
VALID_OL_VERSIONS=("8" "9" "10")
VALID_DB_VERSIONS=("19c" "21c" "23ai" "26ai")
VALID_DB_EDITIONS=("free" "enterprise" "xe")
VALID_DB_SOURCES=("registry" "oracle-github" "project-dockerfile")
VALID_ORDS_MODES=("standalone" "tomcat")
VALID_SSL_TYPES=("self-signed" "acme" "custom-ca")
VALID_PROXY_TYPES=("traefik" "caddy" "npm")
VALID_SECRETS_PROVIDERS=("manual" "bitwarden" "vaultwarden" "infisical" "infisical-selfhosted" "env")
VALID_RUNTIMES=("docker" "podman" "kubernetes")
VALID_JAVA_VERSIONS=("17" "21")

# Check if value is in array
in_array() {
    local value="$1"
    shift
    local arr=("$@")

    for item in "${arr[@]}"; do
        if [ "$item" = "$value" ]; then
            return 0
        fi
    done
    return 1
}

# Validate Oracle Linux version
validate_ol_version() {
    local version="$1"

    if ! in_array "$version" "${VALID_OL_VERSIONS[@]}"; then
        log_error "Invalid Oracle Linux version: $version"
        log_error "Valid values: ${VALID_OL_VERSIONS[*]}"
        return 1
    fi
    return 0
}

# Validate database version
validate_db_version() {
    local version="$1"

    if ! in_array "$version" "${VALID_DB_VERSIONS[@]}"; then
        log_error "Invalid database version: $version"
        log_error "Valid values: ${VALID_DB_VERSIONS[*]}"
        return 1
    fi
    return 0
}

# Validate database edition
validate_db_edition() {
    local edition="$1"

    if ! in_array "$edition" "${VALID_DB_EDITIONS[@]}"; then
        log_error "Invalid database edition: $edition"
        log_error "Valid values: ${VALID_DB_EDITIONS[*]}"
        return 1
    fi
    return 0
}

# Validate ORDS mode
validate_ords_mode() {
    local mode="$1"

    if ! in_array "$mode" "${VALID_ORDS_MODES[@]}"; then
        log_error "Invalid ORDS mode: $mode"
        log_error "Valid values: ${VALID_ORDS_MODES[*]}"
        return 1
    fi
    return 0
}

# Validate SSL type
validate_ssl_type() {
    local type="$1"

    if ! in_array "$type" "${VALID_SSL_TYPES[@]}"; then
        log_error "Invalid SSL type: $type"
        log_error "Valid values: ${VALID_SSL_TYPES[*]}"
        return 1
    fi
    return 0
}

# Validate proxy type
validate_proxy_type() {
    local type="$1"

    if ! in_array "$type" "${VALID_PROXY_TYPES[@]}"; then
        log_error "Invalid proxy type: $type"
        log_error "Valid values: ${VALID_PROXY_TYPES[*]}"
        return 1
    fi
    return 0
}

# Validate database source
validate_db_source() {
    local source="$1"

    if [ -z "$source" ]; then
        return 0  # Optional, uses default
    fi

    if ! in_array "$source" "${VALID_DB_SOURCES[@]}"; then
        log_error "Invalid database source: $source"
        log_error "Valid values: ${VALID_DB_SOURCES[*]}"
        return 1
    fi
    return 0
}

# Validate secrets provider
validate_secrets_provider() {
    local provider="$1"

    if [ -z "$provider" ]; then
        return 0  # Optional, uses default
    fi

    if ! in_array "$provider" "${VALID_SECRETS_PROVIDERS[@]}"; then
        log_error "Invalid secrets provider: $provider"
        log_error "Valid values: ${VALID_SECRETS_PROVIDERS[*]}"
        return 1
    fi
    return 0
}

# Validate port number
validate_port() {
    local port="$1"
    local name="$2"

    if [ -z "$port" ]; then
        return 0  # Optional
    fi

    if ! [[ "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
        log_error "Invalid $name port: $port (must be 1-65535)"
        return 1
    fi
    return 0
}

# Validate memory format (e.g., 4g, 512m)
validate_memory() {
    local mem="$1"
    local name="$2"

    if [ -z "$mem" ]; then
        return 0  # Optional
    fi

    if ! [[ "$mem" =~ ^[0-9]+[gGmM]?$ ]]; then
        log_error "Invalid $name memory format: $mem (use format like 4g, 512m)"
        return 1
    fi
    return 0
}

# Validate version compatibility
validate_compatibility() {
    local db_version="$1"
    local ol_version="$2"

    # Check compatibility rules
    case "$db_version" in
        19c|21c)
            if [ "$ol_version" = "10" ]; then
                log_error "Database $db_version is not compatible with Oracle Linux 10"
                log_error "Use Oracle Linux 7 or 8 for $db_version"
                return 1
            fi
            ;;
        23ai)
            if [ "$ol_version" = "7" ]; then
                log_error "Database 23ai requires Oracle Linux 8 or newer"
                return 1
            fi
            ;;
        26ai)
            # 26ai supports OL 8, 9, 10
            ;;
    esac

    return 0
}

# Validate Java version for OL version
validate_java_version() {
    local ol_version="$1"
    local java_version="$2"

    # OL10 requires Java 21
    if [ "$ol_version" = "10" ] && [ "$java_version" = "17" ]; then
        log_warn "Oracle Linux 10 works best with Java 21, using Java 17 may cause issues"
    fi

    return 0
}

# Validate all configuration
validate_all() {
    local errors=0

    log_step "Validating configuration..."

    # Get effective values
    local ol="${OL_VERSION:-$DEFAULT_OL_VERSION}"
    local db="${DB_VERSION:-$DEFAULT_DB_VERSION}"
    local edition="${DB_EDITION:-$DEFAULT_DB_EDITION}"
    local db_source="${DB_SOURCE:-$DEFAULT_DB_SOURCE}"
    local ords="${ORDS_MODE:-$DEFAULT_ORDS_MODE}"
    local ssl="${SSL_TYPE:-$DEFAULT_SSL_TYPE}"
    local proxy="${PROXY_TYPE:-$DEFAULT_PROXY_TYPE}"
    local secrets="${SECRETS_PROVIDER:-$DEFAULT_SECRETS_PROVIDER}"
    local java="${JAVA_VERSION:-$DEFAULT_JAVA_VERSION}"

    # Validate individual values
    validate_ol_version "$ol" || ((errors++))
    validate_db_version "$db" || ((errors++))
    validate_db_edition "$edition" || ((errors++))
    validate_db_source "$db_source" || ((errors++))
    validate_ords_mode "$ords" || ((errors++))
    validate_ssl_type "$ssl" || ((errors++))
    validate_proxy_type "$proxy" || ((errors++))
    validate_secrets_provider "$secrets" || ((errors++))

    # Validate ports
    validate_port "$PROXY_HTTP_PORT" "proxy HTTP" || ((errors++))
    validate_port "$PROXY_HTTPS_PORT" "proxy HTTPS" || ((errors++))
    validate_port "$PROXY_ADMIN_PORT" "proxy admin" || ((errors++))
    validate_port "$MCP_PORT" "MCP" || ((errors++))

    # Validate memory limits
    validate_memory "$DB_MEMORY_LIMIT" "database" || ((errors++))
    validate_memory "$SERVER_MEMORY_LIMIT" "server" || ((errors++))

    # Validate compatibility
    validate_compatibility "$db" "$ol" || ((errors++))
    validate_java_version "$ol" "$java" || ((errors++))

    # Check ACME requirements
    if [ "$ssl" = "acme" ]; then
        if [ -z "$SSL_DOMAIN" ]; then
            log_error "ACME SSL requires --ssl-domain"
            ((errors++))
        fi
        if [ -z "$SSL_EMAIL" ]; then
            log_error "ACME SSL requires --ssl-email"
            ((errors++))
        fi
    fi

    # Check Data Guard requirements
    if [ "$ENABLE_DATAGUARD" = "true" ] && [ "$edition" != "enterprise" ]; then
        log_error "Data Guard requires Enterprise Edition"
        ((errors++))
    fi

    # Check Bitwarden requirements
    if [ "$secrets" = "bitwarden" ] || [ "$secrets" = "vaultwarden" ]; then
        if [ -z "$BWS_ACCESS_TOKEN" ]; then
            log_error "Bitwarden/Vaultwarden requires --bws-token"
            ((errors++))
        fi
        if [ -z "$BWS_PROJECT_ID" ]; then
            log_error "Bitwarden/Vaultwarden requires --bws-project"
            ((errors++))
        fi
    fi

    if [ $errors -eq 0 ]; then
        log_success "Configuration is valid"
        return 0
    else
        log_error "Found $errors validation error(s)"
        return 1
    fi
}
