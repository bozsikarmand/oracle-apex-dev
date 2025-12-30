#!/bin/bash
################################################################################
# Oracle APEX Installation with Secret Management
# Unified installer that handles secret provider selection and installation
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source utilities
if [ -f "$SCRIPT_DIR/backbone/utils/colors.sh" ]; then
    source "$SCRIPT_DIR/backbone/utils/colors.sh"
fi
if [ -f "$SCRIPT_DIR/backbone/utils/logging.sh" ]; then
    source "$SCRIPT_DIR/backbone/utils/logging.sh"
fi
if [ -f "$SCRIPT_DIR/backbone/utils/banner.sh" ]; then
    source "$SCRIPT_DIR/backbone/utils/banner.sh"
fi

# Fallback logging if not sourced
if ! command -v log_info &> /dev/null; then
    log_info() { echo "[INFO] $1"; }
    log_success() { echo "[SUCCESS] $1"; }
    log_error() { echo "[ERROR] $1"; }
    log_warn() { echo "[WARN] $1"; }
fi

# Source secret management modules
source "$SCRIPT_DIR/secrets/provider-interface.sh"
source "$SCRIPT_DIR/secrets/select-provider.sh"
source "$SCRIPT_DIR/secrets/validate-password.sh"

################################################################################
# Configuration
################################################################################
INSTALL_APEX="${BAW_AUTO_INSTALL_APEX_ON_STARTUP:-true}"
ORDS_DEPLOYMENT_MODE="${BAW_ORDS_DEPLOYMENT_MODE:-standalone}"

################################################################################
# Banner
################################################################################
clear
echo ""
echo "=============================================="
echo " Oracle APEX Installation with Secret Manager"
echo "=============================================="
echo ""
echo "This installer will:"
echo "  1. Configure secret management"
echo "  2. Validate passwords"
echo "  3. Install Oracle APEX"
echo "  4. Configure ORDS (${ORDS_DEPLOYMENT_MODE} mode)"
echo ""

################################################################################
# Step 1: Secret Provider Selection
################################################################################
step_select_provider() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 1: Secret Management Configuration"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Try auto-detection first
    local detected=$(detect_provider)
    if [ -n "$detected" ]; then
        echo ""
        log_info "Auto-detected provider: $detected"
        read -p "Use this provider? [Y/n]: " confirm
        if [[ ! "$confirm" =~ ^[Nn]$ ]]; then
            export SECRETS_PROVIDER="$detected"
            log_success "Using provider: $SECRETS_PROVIDER"
            return 0
        fi
    fi

    # Interactive selection
    select_secret_provider
}

################################################################################
# Step 2: Load Secrets
################################################################################
step_load_secrets() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 2: Loading Secrets"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if ! load_secrets; then
        log_error "Failed to load secrets"
        return 1
    fi

    log_success "Secrets loaded successfully"
}

################################################################################
# Step 3: Validate Secrets
################################################################################
step_validate_secrets() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 3: Validating Passwords"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if ! validate_secrets; then
        log_error "Password validation failed"
        echo ""
        log_info "Passwords must meet Oracle requirements:"
        show_password_requirements
        return 1
    fi

    log_success "All passwords validated"
}

################################################################################
# Step 4: Export for Container
################################################################################
step_export_for_container() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 4: Preparing Environment"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # Export additional required variables
    export BAW_DB_PASS="${BAW_DB_PASSWORD}"
    export ORACLE_PWD="${BAW_DB_PASSWORD}"

    # Set ORDS deployment mode
    export BAW_ORDS_DEPLOYMENT_MODE="${ORDS_DEPLOYMENT_MODE}"

    log_success "Environment configured"

    echo ""
    echo "Configuration summary:"
    echo "  - Database password: ******* (${#BAW_DB_PASSWORD} chars)"
    echo "  - APEX Admin password: ******* (${#BAW_APEX_ADMIN_PASSWORD} chars)"
    echo "  - ORDS mode: ${ORDS_DEPLOYMENT_MODE}"
    echo "  - Secret provider: ${SECRETS_PROVIDER}"
}

################################################################################
# Step 5: Run APEX Installation
################################################################################
step_run_installation() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 5: Installing Oracle APEX"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    local install_script="$SCRIPT_DIR/oracle/apex/install.sh"

    if [ ! -f "$install_script" ]; then
        log_error "Installation script not found: $install_script"
        return 1
    fi

    log_info "Starting APEX installation..."
    echo ""

    # Run the installation
    bash "$install_script"
    local result=$?

    if [ $result -eq 0 ]; then
        log_success "APEX installation completed"
    else
        log_error "APEX installation failed with exit code: $result"
        return $result
    fi
}

################################################################################
# Step 6: Configure ORDS Deployment Mode
################################################################################
step_configure_ords_mode() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " Step 6: Configuring ORDS (${ORDS_DEPLOYMENT_MODE})"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    case "$ORDS_DEPLOYMENT_MODE" in
        tomcat)
            log_info "Setting up Tomcat for ORDS..."
            local tomcat_script="$SCRIPT_DIR/oracle/admin/setup-tomcat.sh"

            if [ -f "$tomcat_script" ]; then
                bash "$tomcat_script"
                log_success "Tomcat configured for ORDS"
            else
                log_error "Tomcat setup script not found"
                return 1
            fi
            ;;
        standalone|*)
            log_info "Using standalone ORDS (Jetty)"
            log_success "Standalone ORDS is ready"
            ;;
    esac
}

################################################################################
# Summary
################################################################################
show_summary() {
    echo ""
    echo "=============================================="
    echo " Installation Complete!"
    echo "=============================================="
    echo ""
    echo "Summary:"
    echo "  - Secret Provider: ${SECRETS_PROVIDER}"
    echo "  - ORDS Mode: ${ORDS_DEPLOYMENT_MODE}"
    echo ""

    case "$ORDS_DEPLOYMENT_MODE" in
        tomcat)
            echo "To start ORDS (Tomcat):"
            echo "  start-tomcat"
            echo ""
            echo "APEX URLs:"
            echo "  HTTP:  http://localhost:8080/ords/apex"
            echo "  HTTPS: https://localhost:9443/ords/apex"
            ;;
        standalone|*)
            echo "To start ORDS (Standalone):"
            echo "  start-apex"
            echo "  start-ords-https  (for HTTPS)"
            echo ""
            echo "APEX URLs:"
            echo "  HTTP:  http://localhost:8080/ords/apex"
            echo "  HTTPS: https://localhost:9443/ords/apex"
            ;;
    esac

    echo ""
    echo "APEX Admin:"
    echo "  URL: https://localhost:9443/ords/apex_admin"
    echo "  User: ADMIN"
    echo ""
    echo "Note: Self-signed certificate - accept the browser warning"
    echo ""
}

################################################################################
# Main
################################################################################
main() {
    case "$1" in
        --select-provider)
            select_secret_provider
            ;;
        --validate)
            step_load_secrets && step_validate_secrets
            ;;
        --dry-run)
            step_select_provider
            step_load_secrets
            step_validate_secrets
            step_export_for_container
            echo ""
            log_info "Dry run complete - no installation performed"
            ;;
        --help)
            echo "Usage: $0 [options]"
            echo ""
            echo "Options:"
            echo "  --select-provider   Only run provider selection"
            echo "  --validate          Only validate secrets"
            echo "  --dry-run           Run all steps except installation"
            echo "  --help              Show this help"
            echo ""
            echo "Environment variables:"
            echo "  SECRETS_PROVIDER                Provider to use (skip selection)"
            echo "  BAW_ORDS_DEPLOYMENT_MODE ORDS mode: standalone|tomcat"
            echo ""
            echo "Providers:"
            echo "  manual, bitwarden, vaultwarden, infisical, infisical-selfhosted, env"
            ;;
        *)
            # Full installation flow
            step_select_provider || exit 1
            step_load_secrets || exit 1
            step_validate_secrets || exit 1
            step_export_for_container || exit 1
            step_run_installation || exit 1
            step_configure_ords_mode || exit 1
            show_summary
            ;;
    esac
}

main "$@"
