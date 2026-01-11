#!/bin/bash
################################################################################
# Database Container Startup Script: Install Custom Schema
#
# This script runs automatically after Oracle Database starts.
# It installs custom schemas, JAR dependencies, Java classes, and PL/SQL packages.
#
# Location: /opt/oracle/scripts/startup/01_install_custom_schema.sh
# The Oracle container automatically runs scripts in this directory after DB startup.
#
# IMPORTANT: This script uses a marker file to ensure it only runs ONCE.
# The marker is stored in the persistent data volume, so it survives restarts.
# To force re-installation, delete the marker file or set BAW_FORCE_REINSTALL=true
################################################################################

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

echo ""
echo -e "${CYAN}========================================"
echo " Custom Schema Installation (Database)"
echo "========================================${NC}"
echo ""

################################################################################
# Marker file for first-run detection
# Stored in persistent volume so it survives container restarts
################################################################################
MARKER_DIR="/opt/oracle/oradata/.apex_installed"
MARKER_FILE="${MARKER_DIR}/custom_schema_installed.marker"

# Check if this is a restart (marker exists) and force reinstall is not set
if [ -f "${MARKER_FILE}" ] && [ "${BAW_FORCE_REINSTALL:-false}" != "true" ]; then
    log_info "Custom schema already installed (marker: ${MARKER_FILE})"
    log_info "Skipping installation. To reinstall, set BAW_FORCE_REINSTALL=true"
    exit 0
fi

################################################################################
# Check if custom schema installation is enabled
################################################################################
if [ "${BAW_INSTALL_CUSTOM_SCHEMA:-true}" != "true" ]; then
    log_info "Custom schema installation disabled (BAW_INSTALL_CUSTOM_SCHEMA != true)"
    exit 0
fi

################################################################################
# Load secrets
################################################################################
load_secret() {
    local secret_name="$1"
    local secret_file="/run/secrets/${secret_name}"
    if [ -f "$secret_file" ]; then
        cat "$secret_file"
    fi
}

# Export passwords for install-custom-schema.sh
export BAW_DB_PASSWORD=$(load_secret "apex-dev_db_password")
export BAW_WORKSPACE_PASSWORD=$(load_secret "apex-dev_workspace_password")
export BAW_LIB_PASSWORD=$(load_secret "apex-dev_lib_password")
export BAW_LIB_LOG_PASSWORD=$(load_secret "apex-dev_lib_log_password")

# Database connection settings (localhost since we're in the DB container)
export BAW_DB_HOST="${BAW_DB_HOST:-localhost}"
export BAW_DB_PORT="${BAW_DB_PORT:-1521}"
export BAW_DB_SERVICE="${BAW_DB_SERVICE:-${ORACLE_PDB:-FREEPDB1}}"
export BAW_DB_ADMIN_USER="${BAW_DB_ADMIN_USER:-system}"
export BAW_WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-CENTRAL}"

log_info "Configuration:"
log_info "  DB_HOST: $BAW_DB_HOST"
log_info "  DB_PORT: $BAW_DB_PORT"
log_info "  DB_SERVICE: $BAW_DB_SERVICE"
log_info "  WORKSPACE_SCHEMA: $BAW_WORKSPACE_SCHEMA"

################################################################################
# Wait for PDB to be ready
################################################################################
log_info "Waiting for PDB ($BAW_DB_SERVICE) to be ready..."

MAX_WAIT=60
WAITED=0
while [ "$WAITED" -lt "$MAX_WAIT" ]; do
    if sqlplus -s "/ as sysdba" <<< "SELECT 1 FROM DUAL;" 2>/dev/null | grep -q "1"; then
        log_success "Database is ready"
        break
    fi
    sleep 2
    WAITED=$((WAITED + 2))
done

if [ "$WAITED" -ge "$MAX_WAIT" ]; then
    log_error "Timeout waiting for database"
    exit 1
fi

################################################################################
# Run custom schema installation
################################################################################
CUSTOM_SCHEMA_SCRIPT="/opt/oracle/sql/install-custom-schema.sh"

if [ -x "$CUSTOM_SCHEMA_SCRIPT" ]; then
    log_info "Running custom schema installation..."

    # Run the script
    set +e
    "$CUSTOM_SCHEMA_SCRIPT"
    EXIT_CODE=$?
    set -e

    if [ $EXIT_CODE -eq 0 ]; then
        log_success "Custom schema installation completed successfully"
    else
        log_warn "Custom schema installation exited with code: $EXIT_CODE"
        log_warn "Check the output above for details"
    fi
else
    log_warn "Custom schema script not found at $CUSTOM_SCHEMA_SCRIPT"
    log_info "Skipping custom schema installation"
fi

################################################################################
# Create marker file to prevent re-installation on restart
################################################################################
mkdir -p "${MARKER_DIR}"
cat > "${MARKER_FILE}" << EOF
# Custom Schema Installation Marker
# This file prevents re-installation on container restart
# Delete this file or set BAW_FORCE_REINSTALL=true to reinstall
installed_at=$(date -Iseconds)
workspace_schema=${BAW_WORKSPACE_SCHEMA:-CENTRAL}
EOF
log_success "Installation marker created: ${MARKER_FILE}"

echo ""
log_success "Database startup script completed"
echo ""
