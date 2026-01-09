#!/bin/bash
################################################################################
# Podman Secrets Management
#
# This script provides helper functions for managing secrets using Podman's
# built-in secret management system.
################################################################################

SECRET_PREFIX="apex-dev"

# All secret names used by this project
SECRET_NAMES=(
    "db_password"
    "apex_admin_password"
    "apex_public_user_password"
    "apex_listener_password"
    "apex_rest_public_user_password"
    "dev_password"
    "workspace_password"
    "lib_password"
    "lib_log_password"
)

################################################################################
# Create a single secret
# Arguments:
#   $1 - secret name (without prefix)
#   $2 - secret value
# Returns:
#   0 on success, 1 on failure
################################################################################
create_secret() {
    local name="${SECRET_PREFIX}_$1"
    local value="$2"

    if [ -z "$value" ]; then
        echo "Warning: Empty value for secret $name, skipping" >&2
        return 1
    fi

    # Remove existing secret if it exists
    podman secret rm "$name" 2>/dev/null || true

    # Create new secret
    if echo -n "$value" | podman secret create "$name" - >/dev/null 2>&1; then
        return 0
    else
        echo "Error: Failed to create secret $name" >&2
        return 1
    fi
}

################################################################################
# Check if a secret exists
# Arguments:
#   $1 - secret name (without prefix)
# Returns:
#   0 if exists, 1 if not
################################################################################
secret_exists() {
    local name="${SECRET_PREFIX}_$1"
    podman secret inspect "$name" &>/dev/null
}

################################################################################
# Delete a single secret
# Arguments:
#   $1 - secret name (without prefix)
# Returns:
#   0 on success, 1 on failure
################################################################################
delete_secret() {
    local name="${SECRET_PREFIX}_$1"
    podman secret rm "$name" 2>/dev/null
}

################################################################################
# Delete all project secrets
################################################################################
delete_all_secrets() {
    local deleted=0
    for secret_name in "${SECRET_NAMES[@]}"; do
        if delete_secret "$secret_name" 2>/dev/null; then
            ((deleted++))
        fi
    done
    echo "Deleted $deleted secrets"
}

################################################################################
# List all project secrets
################################################################################
list_secrets() {
    echo "Project secrets (prefix: ${SECRET_PREFIX}_):"
    echo ""
    podman secret ls --format "table {{.Name}}\t{{.CreatedAt}}" | grep "^${SECRET_PREFIX}_" || echo "  No secrets found"
}

################################################################################
# Check if all required secrets exist
# Returns:
#   0 if all exist, 1 if any missing
################################################################################
check_required_secrets() {
    local missing=0
    local required_secrets=("db_password" "apex_admin_password")

    for secret_name in "${required_secrets[@]}"; do
        if ! secret_exists "$secret_name"; then
            echo "Missing required secret: ${SECRET_PREFIX}_${secret_name}" >&2
            ((missing++))
        fi
    done

    return $missing
}

################################################################################
# Create all secrets from environment variables
# Expects variables: BAW_DB_PASSWORD, BAW_APEX_ADMIN_PASSWORD, etc.
################################################################################
create_all_secrets_from_env() {
    local created=0
    local failed=0

    # Map of secret names to environment variable names
    declare -A secret_env_map=(
        ["db_password"]="BAW_DB_PASSWORD"
        ["apex_admin_password"]="BAW_APEX_ADMIN_PASSWORD"
        ["apex_public_user_password"]="BAW_APEX_PUBLIC_USER_PASSWORD"
        ["apex_listener_password"]="BAW_APEX_LISTENER_PASSWORD"
        ["apex_rest_public_user_password"]="BAW_APEX_REST_PUBLIC_USER_PASSWORD"
        ["dev_password"]="BAW_DEV_PASSWORD"
        ["workspace_password"]="BAW_WORKSPACE_PASSWORD"
        ["lib_password"]="BAW_LIB_PASSWORD"
        ["lib_log_password"]="BAW_LIB_LOG_PASSWORD"
    )

    for secret_name in "${SECRET_NAMES[@]}"; do
        local env_var="${secret_env_map[$secret_name]}"
        local value="${!env_var}"

        if [ -n "$value" ]; then
            if create_secret "$secret_name" "$value"; then
                ((created++))
            else
                ((failed++))
            fi
        fi
    done

    echo "Created $created secrets, $failed failed"
    return $failed
}

################################################################################
# Get the full secret name with prefix
# Arguments:
#   $1 - secret name (without prefix)
# Output:
#   Full secret name
################################################################################
get_secret_name() {
    echo "${SECRET_PREFIX}_$1"
}

################################################################################
# Get the secret file path inside container
# Arguments:
#   $1 - secret name (without prefix)
# Output:
#   Path to secret file
################################################################################
get_secret_path() {
    echo "/run/secrets/${SECRET_PREFIX}_$1"
}

################################################################################
# Read a secret value inside container
# Arguments:
#   $1 - secret name (without prefix)
# Output:
#   Secret value
################################################################################
read_secret() {
    local path="/run/secrets/${SECRET_PREFIX}_$1"
    if [ -f "$path" ]; then
        cat "$path"
    else
        echo "Error: Secret file not found: $path" >&2
        return 1
    fi
}

################################################################################
# Export secret to environment variable (for use inside container)
# Arguments:
#   $1 - secret name (without prefix)
#   $2 - environment variable name to export to
################################################################################
export_secret_to_env() {
    local secret_name="$1"
    local env_name="$2"
    local value

    if value=$(read_secret "$secret_name"); then
        export "$env_name"="$value"
        return 0
    fi
    return 1
}
