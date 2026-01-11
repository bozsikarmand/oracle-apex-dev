#!/bin/bash
################################################################################
# Database Container Startup Script: Install APEX
#
# This script runs automatically after Oracle Database starts.
# It installs Oracle APEX into the database.
#
# Location: /opt/oracle/scripts/startup/00_install_apex.sh
# The Oracle container automatically runs scripts in this directory after DB startup.
#
# NOTE: This runs BEFORE 01_install_custom_schema.sh (alphabetical order)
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
echo " APEX Installation (Database Container)"
echo "========================================${NC}"
echo ""

################################################################################
# Marker file for first-run detection
# Stored in persistent volume so it survives container restarts
################################################################################
MARKER_DIR="/opt/oracle/oradata/.apex_installed"
MARKER_FILE="${MARKER_DIR}/apex_installed.marker"

# Check if this is a restart (marker exists) and force reinstall is not set
if [ -f "${MARKER_FILE}" ] && [ "${BAW_FORCE_REINSTALL:-false}" != "true" ]; then
    log_info "APEX already installed (marker: ${MARKER_FILE})"
    log_info "Skipping installation. To reinstall, set BAW_FORCE_REINSTALL=true"
    exit 0
fi

################################################################################
# Check if APEX installation is enabled
################################################################################
if [ "${BAW_INSTALL_APEX:-true}" != "true" ]; then
    log_info "APEX installation disabled (BAW_INSTALL_APEX != true)"
    exit 0
fi

################################################################################
# Check if APEX files are available
################################################################################
APEX_DIR="/opt/oracle/apex"

if [ ! -d "$APEX_DIR" ]; then
    log_warn "APEX directory not found at $APEX_DIR"
    log_info "APEX files should be mounted from server container or downloaded"
    log_info "Skipping APEX installation"
    exit 0
fi

if [ ! -f "$APEX_DIR/apexins.sql" ]; then
    log_warn "APEX installation script not found at $APEX_DIR/apexins.sql"
    exit 0
fi

APEX_SIZE=$(du -sh "$APEX_DIR" 2>/dev/null | cut -f1)
log_info "APEX files found: $APEX_SIZE"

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

# Load passwords from secrets
DB_PASSWORD=$(load_secret "apex-dev_db_password")
APEX_ADMIN_PASSWORD=$(load_secret "apex-dev_apex_admin_password")
DEV_PASSWORD=$(load_secret "apex-dev_dev_password")
WORKSPACE_PASSWORD=$(load_secret "apex-dev_workspace_password")

# Fallback to environment variables if secrets not available
DB_PASSWORD="${DB_PASSWORD:-${ORACLE_PWD}}"
APEX_ADMIN_PASSWORD="${APEX_ADMIN_PASSWORD:-${DB_PASSWORD}}"

if [ -z "$DB_PASSWORD" ]; then
    log_error "Database password not found in secrets or environment"
    exit 1
fi

# Configuration
DB_SERVICE="${ORACLE_PDB:-FREEPDB1}"
APEX_ADMIN_USERNAME="${BAW_APEX_ADMIN_USERNAME:-ADMIN}"
APEX_EMAIL="${BAW_APEX_EMAIL:-admin@localhost}"
DEV_WORKSPACE="${BAW_DEV_WORKSPACE:-}"
DEV_USERNAME="${BAW_DEV_USERNAME:-}"
DEV_EMAIL="${BAW_DEV_EMAIL:-}"

log_info "Configuration:"
log_info "  PDB: $DB_SERVICE"
log_info "  APEX Admin: $APEX_ADMIN_USERNAME"
log_info "  Developer Workspace: ${DEV_WORKSPACE:-<not configured>}"

################################################################################
# Check if APEX is already installed
################################################################################
log_info "Checking for existing APEX installation..."

APEX_INSTALLED=$(sqlplus -s "/ as sysdba" << EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SELECT COUNT(*) FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

if [ "${APEX_INSTALLED}" != "0" ] && [ -n "${APEX_INSTALLED}" ]; then
    log_info "APEX is already installed"

    # Show version
    sqlplus -s "/ as sysdba" << EOF
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SELECT 'APEX Version: ' || version || ' (' || status || ')' FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF

    # Still configure users and workspaces
    log_info "Configuring APEX users..."
else
    ############################################################################
    # Create Tablespaces
    ############################################################################
    log_info "Creating APEX tablespaces..."

    sqlplus -s "/ as sysdba" << EOF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SET SERVEROUTPUT ON

DECLARE
    v_count NUMBER;
BEGIN
    -- Create APEX tablespace
    SELECT COUNT(*) INTO v_count FROM dba_tablespaces WHERE tablespace_name = 'APEX';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLESPACE APEX DATAFILE '/opt/oracle/oradata/FREE/${DB_SERVICE}/apex01.dbf' SIZE 500M AUTOEXTEND ON NEXT 100M MAXSIZE UNLIMITED]';
        DBMS_OUTPUT.PUT_LINE('APEX tablespace created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('APEX tablespace already exists');
    END IF;

    -- Create APEX_FILES tablespace
    SELECT COUNT(*) INTO v_count FROM dba_tablespaces WHERE tablespace_name = 'APEX_FILES';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLESPACE APEX_FILES DATAFILE '/opt/oracle/oradata/FREE/${DB_SERVICE}/apex_files01.dbf' SIZE 500M AUTOEXTEND ON NEXT 100M MAXSIZE UNLIMITED]';
        DBMS_OUTPUT.PUT_LINE('APEX_FILES tablespace created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('APEX_FILES tablespace already exists');
    END IF;
END;
/
EXIT
EOF

    log_success "Tablespaces ready"

    ############################################################################
    # Install APEX
    ############################################################################
    log_info "Installing APEX (this takes 3-5 minutes)..."
    echo ""
    echo -e "\e[1m☕ Grab a cup of coffee and relax...\e[0m"
    echo -e "\e[1m   Installing Oracle APEX... 🚀\e[0m"
    echo ""

    cd "$APEX_DIR"

    sqlplus -s "/ as sysdba" << EOF 2>&1 | tee /tmp/apex_install.log
ALTER SESSION SET CONTAINER=$DB_SERVICE;
@apexins.sql APEX APEX_FILES TEMP /i/
EXIT
EOF

    # Verify installation
    APEX_CHECK=$(sqlplus -s "/ as sysdba" << EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SELECT COUNT(*) FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

    if [ "${APEX_CHECK}" != "0" ] && [ -n "${APEX_CHECK}" ]; then
        log_success "APEX installed successfully"
    else
        log_error "APEX installation failed"
        tail -50 /tmp/apex_install.log
        exit 1
    fi
fi

################################################################################
# Configure APEX Admin User
################################################################################
log_info "Configuring APEX ADMIN user..."

sqlplus -s "/ as sysdba" << EOF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SET SERVEROUTPUT ON

BEGIN
    -- Set workspace context to INTERNAL
    APEX_UTIL.SET_WORKSPACE('INTERNAL');
    APEX_UTIL.SET_SECURITY_GROUP_ID(10);

    -- Remove existing ADMIN user if exists
    BEGIN
        APEX_UTIL.REMOVE_USER(p_user_name => '${APEX_ADMIN_USERNAME}');
        DBMS_OUTPUT.PUT_LINE('Removed existing ${APEX_ADMIN_USERNAME} user');
    EXCEPTION
        WHEN OTHERS THEN NULL;
    END;

    -- Create fresh ADMIN user
    APEX_UTIL.CREATE_USER(
        p_user_name => '${APEX_ADMIN_USERNAME}',
        p_email_address => '${APEX_EMAIL}',
        p_web_password => '${APEX_ADMIN_PASSWORD}',
        p_developer_privs => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
        p_change_password_on_first_use => 'N'
    );

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('${APEX_ADMIN_USERNAME} user created in INTERNAL workspace');
END;
/

-- Unlock APEX accounts
ALTER USER APEX_PUBLIC_USER ACCOUNT UNLOCK;
ALTER USER APEX_PUBLIC_USER IDENTIFIED BY "${APEX_ADMIN_PASSWORD}";

BEGIN
    EXECUTE IMMEDIATE 'ALTER USER APEX_PUBLIC_ROUTER ACCOUNT UNLOCK';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

GRANT CREATE SESSION TO APEX_PUBLIC_USER;

EXIT
EOF

log_success "APEX ADMIN configured"

################################################################################
# Create Developer Workspace (if configured)
################################################################################
if [ -n "$DEV_WORKSPACE" ] && [ -n "$DEV_USERNAME" ] && [ -n "$DEV_EMAIL" ] && [ -n "$DEV_PASSWORD" ]; then
    log_info "Creating developer workspace: $DEV_WORKSPACE"

    # Create Oracle schema
    sqlplus -s "/ as sysdba" << EOF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SET SERVEROUTPUT ON

DECLARE
    v_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_user_exists FROM dba_users WHERE username = UPPER('${DEV_WORKSPACE}');

    IF v_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER ${DEV_WORKSPACE} IDENTIFIED BY "${WORKSPACE_PASSWORD:-${DEV_PASSWORD}}"';
        EXECUTE IMMEDIATE 'GRANT CONNECT, RESOURCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE VIEW, CREATE SYNONYM, CREATE PROCEDURE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE TRIGGER, CREATE SEQUENCE, CREATE TYPE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JOB, UNLIMITED TABLESPACE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JAVA SOURCE, CREATE JAVA CLASS TO ${DEV_WORKSPACE}';
        DBMS_OUTPUT.PUT_LINE('Schema ${DEV_WORKSPACE} created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Schema ${DEV_WORKSPACE} already exists');
    END IF;
END;
/
EXIT
EOF

    # Create APEX workspace and user
    sqlplus -s "/ as sysdba" << EOF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SET SERVEROUTPUT ON

DECLARE
    v_workspace_id NUMBER;
    v_workspace_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_workspace_exists FROM apex_workspaces WHERE workspace = UPPER('${DEV_WORKSPACE}');

    IF v_workspace_exists > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Removing existing workspace ${DEV_WORKSPACE}...');
        APEX_INSTANCE_ADMIN.REMOVE_WORKSPACE(
            p_workspace => UPPER('${DEV_WORKSPACE}'),
            p_drop_users => 'N',
            p_drop_tablespaces => 'N'
        );
        COMMIT;
    END IF;

    -- Create workspace
    APEX_INSTANCE_ADMIN.ADD_WORKSPACE(
        p_workspace => UPPER('${DEV_WORKSPACE}'),
        p_primary_schema => UPPER('${DEV_WORKSPACE}')
    );
    DBMS_OUTPUT.PUT_LINE('Workspace ${DEV_WORKSPACE} created');

    -- Get workspace ID
    SELECT workspace_id INTO v_workspace_id FROM apex_workspaces WHERE workspace = UPPER('${DEV_WORKSPACE}');

    -- Set context and create user
    APEX_UTIL.SET_WORKSPACE(UPPER('${DEV_WORKSPACE}'));
    APEX_UTIL.SET_SECURITY_GROUP_ID(v_workspace_id);

    APEX_UTIL.CREATE_USER(
        p_user_name => UPPER('${DEV_USERNAME}'),
        p_email_address => '${DEV_EMAIL}',
        p_web_password => '${DEV_PASSWORD}',
        p_developer_privs => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
        p_default_schema => UPPER('${DEV_WORKSPACE}'),
        p_change_password_on_first_use => 'N',
        p_account_locked => 'N'
    );
    DBMS_OUTPUT.PUT_LINE('User ${DEV_USERNAME} created');

    COMMIT;
END;
/
EXIT
EOF

    log_success "Developer workspace $DEV_WORKSPACE created with user $DEV_USERNAME"
else
    log_info "Developer workspace not configured (set BAW_DEV_WORKSPACE, BAW_DEV_USERNAME, BAW_DEV_EMAIL)"
fi

################################################################################
# Configure APEX REST users
################################################################################
log_info "Configuring APEX REST users..."

sqlplus -s "/ as sysdba" << EOF
ALTER SESSION SET CONTAINER=$DB_SERVICE;
SET SERVEROUTPUT ON

-- Create/update APEX_LISTENER
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_LISTENER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_LISTENER IDENTIFIED BY "${APEX_ADMIN_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_LISTENER IDENTIFIED BY "${APEX_ADMIN_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER updated');
    END IF;
END;
/

-- Create/update APEX_REST_PUBLIC_USER
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_REST_PUBLIC_USER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${APEX_ADMIN_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${APEX_ADMIN_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER updated');
    END IF;
END;
/

GRANT CREATE SESSION TO APEX_LISTENER;
GRANT CREATE SESSION TO APEX_REST_PUBLIC_USER;

BEGIN
    EXECUTE IMMEDIATE 'ALTER USER APEX_PUBLIC_USER GRANT CONNECT THROUGH APEX_REST_PUBLIC_USER';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

EXIT
EOF

log_success "APEX REST users configured"

################################################################################
# Summary
################################################################################
echo ""
echo -e "${CYAN}========================================"
echo " APEX Installation Complete"
echo "========================================${NC}"
echo ""

sqlplus -s "/ as sysdba" << EOF
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=$DB_SERVICE;

SELECT 'APEX Version: ' || version || ' (' || status || ')' FROM dba_registry WHERE comp_id='APEX';

SELECT 'APEX Schemas: ' || LISTAGG(username, ', ') WITHIN GROUP (ORDER BY username)
FROM dba_users WHERE username LIKE 'APEX%';

EXIT
EOF

################################################################################
# Create marker file to prevent re-installation on restart
################################################################################
mkdir -p "${MARKER_DIR}"
cat > "${MARKER_FILE}" << EOF
# APEX Installation Marker
# This file prevents re-installation on container restart
# Delete this file or set BAW_FORCE_REINSTALL=true to reinstall
installed_at=$(date -Iseconds)
apex_version=$(sqlplus -s "/ as sysdba" <<< "SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=${DB_SERVICE};
SELECT version FROM dba_registry WHERE comp_id='APEX';
EXIT" 2>/dev/null | tr -d '[:space:]')
EOF
log_success "Installation marker created: ${MARKER_FILE}"

echo ""
log_success "APEX installation script completed"
echo ""
