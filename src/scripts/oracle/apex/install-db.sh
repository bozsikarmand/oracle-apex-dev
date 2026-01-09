#!/bin/bash
################################################################################
# Oracle APEX Database Installation Script
# This script runs FROM INSIDE the apex-oracle-database container
# Installs APEX, creates admin user, developer workspace, and custom schema
################################################################################

trap 'echo "ERROR: Script failed at line $LINENO with exit code $?" >&2' ERR

set -e

export TERM="${TERM:-xterm}"

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# With compliant passwords (only safe special characters: _ - . # ! + =),
# no escaping is needed. The passwords work as-is in all contexts.
# See: docs/PASSWORD_REQUIREMENTS.md

################################################################################
# LOGGING SETUP (colors stripped from file)
################################################################################
INSTALL_LOG="/tmp/apex_db_install.log"
# tee to terminal with colors, strip ANSI codes for log file
exec > >(while IFS= read -r line; do
    echo "$line"
    echo "$line" | sed 's/\x1b\[[0-9;]*m//g' >> "${INSTALL_LOG}"
done) 2>&1
echo ""
echo "================================================================================"
echo " APEX Database Installation Log Started: $(date '+%Y-%m-%d %H:%M:%S')"
echo " Log file: ${INSTALL_LOG}"
echo "================================================================================"
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Logging functions
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_step() { echo -e "${CYAN}[STEP]${NC} $1"; }

################################################################################
# Load secrets from Podman secrets (if available)
################################################################################
SECRET_PREFIX="apex-dev"

read_secret() {
    local name="$1"
    local path="/run/secrets/${SECRET_PREFIX}_${name}"
    if [ -f "$path" ]; then
        cat "$path"
    else
        echo ""
    fi
}

# Try to load secrets from /run/secrets/ first, fall back to environment variables
log_info "Loading secrets..."

# Database password - try secret first, then ORACLE_PWD
_SECRET_DB_PASS=$(read_secret "db_password")
if [ -n "$_SECRET_DB_PASS" ]; then
    ORACLE_PWD="$_SECRET_DB_PASS"
    log_info "Loaded db_password from secrets"
fi

# APEX admin password
_SECRET_APEX_PASS=$(read_secret "apex_admin_password")
if [ -n "$_SECRET_APEX_PASS" ]; then
    BAW_APEX_ADMIN_PASSWORD="$_SECRET_APEX_PASS"
    log_info "Loaded apex_admin_password from secrets"
fi

# Dev password
_SECRET_DEV_PASS=$(read_secret "dev_password")
if [ -n "$_SECRET_DEV_PASS" ]; then
    BAW_DEV_PASSWORD="$_SECRET_DEV_PASS"
    log_info "Loaded dev_password from secrets"
fi

# Workspace password
_SECRET_WS_PASS=$(read_secret "workspace_password")
if [ -n "$_SECRET_WS_PASS" ]; then
    BAW_WORKSPACE_PASSWORD="$_SECRET_WS_PASS"
    log_info "Loaded workspace_password from secrets"
fi

# LIB password
_SECRET_LIB_PASS=$(read_secret "lib_password")
if [ -n "$_SECRET_LIB_PASS" ]; then
    BAW_LIB_PASSWORD="$_SECRET_LIB_PASS"
    log_info "Loaded lib_password from secrets"
fi

# LIB_LOG password
_SECRET_LIB_LOG_PASS=$(read_secret "lib_log_password")
if [ -n "$_SECRET_LIB_LOG_PASS" ]; then
    BAW_LIB_LOG_PASSWORD="$_SECRET_LIB_LOG_PASS"
    log_info "Loaded lib_log_password from secrets"
fi

################################################################################
# Configuration from environment variables
################################################################################
DB_SID="${ORACLE_SID:-FREE}"
DB_SERVICE="${ORACLE_PDB:-FREEPDB1}"
SYS_PASSWORD="${ORACLE_PWD}"
APEX_ADMIN_USERNAME="${BAW_APEX_ADMIN_USERNAME:-ADMIN}"
APEX_PASSWORD="${BAW_APEX_ADMIN_PASSWORD:-${ORACLE_PWD}}"
APEX_EMAIL="${BAW_APEX_EMAIL:-admin@localhost}"

# Developer workspace settings
DEV_WORKSPACE="${BAW_DEV_WORKSPACE:-}"
DEV_USERNAME="${BAW_DEV_USERNAME:-}"
DEV_EMAIL="${BAW_DEV_EMAIL:-}"
DEV_PASSWORD="${BAW_DEV_PASSWORD:-}"

# Custom schema settings
WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-CENTRAL}"
WORKSPACE_PASSWORD="${BAW_WORKSPACE_PASSWORD:-${DEV_PASSWORD:-${ORACLE_PWD}}}"
LIB_PASSWORD="${BAW_LIB_PASSWORD:-${ORACLE_PWD}}"
LIB_LOG_PASSWORD="${BAW_LIB_LOG_PASSWORD:-${ORACLE_PWD}}"

# Validate critical settings
if [ -z "$SYS_PASSWORD" ]; then
    log_error "ORACLE_PWD is not set and db_password secret not found!"
    exit 1
fi

# With compliant passwords, use directly (no escaping needed)
SQL_APEX_PASSWORD="$APEX_PASSWORD"
SQL_DEV_PASSWORD="$DEV_PASSWORD"
SQL_WORKSPACE_PASSWORD="$WORKSPACE_PASSWORD"
SQL_LIB_PASSWORD="$LIB_PASSWORD"
SQL_LIB_LOG_PASSWORD="$LIB_LOG_PASSWORD"

log_info "Starting APEX installation in database container..."
log_info "Database SID: ${DB_SID}, PDB: ${DB_SERVICE}"

################################################################################
# Download and extract APEX if not present
################################################################################
APEX_DIR="/opt/oracle/apex"
APEX_VERSION="${BAW_APEX_VERSION:-24.2}"

download_apex() {
    log_info "Checking for APEX installation files..."

    if [ -f "${APEX_DIR}/apexins.sql" ]; then
        log_success "APEX files already present"
        return 0
    fi

    log_info "APEX not found, downloading version ${APEX_VERSION}..."

    # Create directory
    mkdir -p "${APEX_DIR}"

    # Download APEX from Oracle
    # Note: Oracle requires login for downloads, so we use the direct link that works
    APEX_URL="https://download.oracle.com/otn_software/apex/apex_${APEX_VERSION}.zip"
    APEX_ZIP="/tmp/apex.zip"

    log_info "Downloading from: ${APEX_URL}"

    if command -v curl &> /dev/null; then
        curl -L -o "${APEX_ZIP}" "${APEX_URL}" 2>/dev/null || {
            log_error "Failed to download APEX"
            return 1
        }
    elif command -v wget &> /dev/null; then
        wget -q -O "${APEX_ZIP}" "${APEX_URL}" || {
            log_error "Failed to download APEX"
            return 1
        }
    else
        log_error "Neither curl nor wget available for download"
        return 1
    fi

    # Extract
    log_info "Extracting APEX..."
    cd /opt/oracle
    unzip -q "${APEX_ZIP}" || {
        log_error "Failed to extract APEX"
        return 1
    }
    rm -f "${APEX_ZIP}"

    # Verify
    if [ -f "${APEX_DIR}/apexins.sql" ]; then
        log_success "APEX ${APEX_VERSION} downloaded and extracted"
        return 0
    else
        log_error "APEX extraction failed - apexins.sql not found"
        return 1
    fi
}

# Download APEX if needed
download_apex || {
    log_error "Cannot proceed without APEX files"
    exit 1
}

################################################################################
# Find SQLcl or SQL*Plus
################################################################################
find_sql_tool() {
    # Try SQLcl first
    if command -v sql &> /dev/null; then
        echo "sql"
        return 0
    fi

    # Try SQL*Plus
    if command -v sqlplus &> /dev/null; then
        echo "sqlplus"
        return 0
    fi

    # Check common Oracle paths
    local oracle_home="${ORACLE_HOME:-/opt/oracle/product/23ai/dbhomeFree}"
    if [ -f "${oracle_home}/bin/sqlplus" ]; then
        echo "${oracle_home}/bin/sqlplus"
        return 0
    fi

    log_error "Neither SQLcl nor SQL*Plus found!"
    return 1
}

SQL_TOOL=$(find_sql_tool)
log_info "Using SQL tool: ${SQL_TOOL}"

################################################################################
# Find loadjava
################################################################################
find_loadjava() {
    # Check common Oracle paths for 23ai Free
    local paths=(
        "/opt/oracle/product/23ai/dbhomeFree/bin/loadjava"
        "${ORACLE_HOME}/bin/loadjava"
        "/u01/app/oracle/product/23ai/dbhomeFree/bin/loadjava"
    )

    for path in "${paths[@]}"; do
        if [ -f "$path" ]; then
            echo "$path"
            return 0
        fi
    done

    # Try PATH
    if command -v loadjava &> /dev/null; then
        command -v loadjava
        return 0
    fi

    return 1
}

LOADJAVA_CMD=$(find_loadjava) || true
if [ -n "$LOADJAVA_CMD" ]; then
    log_info "Found loadjava: ${LOADJAVA_CMD}"
else
    log_warn "loadjava not found - Java loading will be skipped"
fi

################################################################################
# STEP 1: Wait for Database to be Ready
################################################################################
log_info "Step 1: Waiting for database to be ready..."

MAX_WAIT=120
WAITED=0
while [ $WAITED -lt $MAX_WAIT ]; do
    if $SQL_TOOL -S / as sysdba <<< "SELECT 1 FROM DUAL;" > /dev/null 2>&1; then
        log_success "Database is ready"
        break
    fi
    sleep 5
    WAITED=$((WAITED + 5))
    echo -n "."
done

if [ $WAITED -ge $MAX_WAIT ]; then
    log_error "Timeout waiting for database"
    exit 1
fi

################################################################################
# STEP 2: Create Tablespaces
################################################################################
log_info "Step 2: Creating tablespaces..."

$SQL_TOOL -S / as sysdba << 'EOSQL'
ALTER SESSION SET CONTAINER=FREEPDB1;

DECLARE
    v_count NUMBER;
BEGIN
    -- Create APEX tablespace if it doesn't exist
    SELECT COUNT(*) INTO v_count FROM dba_tablespaces WHERE tablespace_name = 'APEX';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLESPACE APEX DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/apex01.dbf' SIZE 500M AUTOEXTEND ON NEXT 100M MAXSIZE UNLIMITED]';
        DBMS_OUTPUT.PUT_LINE('APEX tablespace created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('APEX tablespace already exists');
    END IF;

    -- Create APEX_FILES tablespace if it doesn't exist
    SELECT COUNT(*) INTO v_count FROM dba_tablespaces WHERE tablespace_name = 'APEX_FILES';
    IF v_count = 0 THEN
        EXECUTE IMMEDIATE q'[CREATE TABLESPACE APEX_FILES DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/apex_files01.dbf' SIZE 500M AUTOEXTEND ON NEXT 100M MAXSIZE UNLIMITED]';
        DBMS_OUTPUT.PUT_LINE('APEX_FILES tablespace created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('APEX_FILES tablespace already exists');
    END IF;
END;
/

EXIT
EOSQL

log_success "Tablespaces ready"

################################################################################
# STEP 3: Install APEX
################################################################################
log_info "Step 3: Installing APEX..."

# Check if APEX is already installed
APEX_INSTALLED=$($SQL_TOOL -S / as sysdba <<EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT COUNT(*) FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

log_info "APEX installation check: '${APEX_INSTALLED}'"

if [ "${APEX_INSTALLED}" != "0" ] && [ -n "${APEX_INSTALLED}" ]; then
    log_warn "APEX is already installed, skipping installation..."

    $SQL_TOOL -S / as sysdba << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT 'Existing APEX: ' || comp_name || ' ' || version || ' (' || status || ')'
FROM dba_registry WHERE comp_id='APEX';
EXIT
EOSQL
else
    # Find APEX installation directory
    APEX_DIR="/opt/oracle/apex"
    if [ ! -d "$APEX_DIR" ]; then
        log_error "APEX directory not found at ${APEX_DIR}"
        exit 1
    fi

    log_info "Installing APEX from ${APEX_DIR}..."
    echo ""
    echo -e "\e[1m☕ Grab a cup of coffee and relax...\e[0m"
    echo -e "\e[1m   Installing Oracle APEX (this takes 3-5 minutes)... 🚀\e[0m"
    echo ""

    # Create installation script
    cat > ${APEX_DIR}/install_apex.sql << 'SQL_EOF'
ALTER SESSION SET CONTAINER=FREEPDB1;
@apexins.sql APEX APEX_FILES TEMP /i/
EXIT
SQL_EOF

    # Run APEX installation from APEX directory
    cd ${APEX_DIR}
    $SQL_TOOL / as sysdba @install_apex.sql 2>&1 | tee /tmp/apex_install_output.log

    # Verify installation
    APEX_STATUS=$($SQL_TOOL -S / as sysdba <<EOF 2>/dev/null | grep -oE 'VALID|INVALID' | head -1
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT status FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

    if [ "$APEX_STATUS" = "VALID" ]; then
        log_success "APEX installed successfully"
    else
        log_warn "APEX installation status: ${APEX_STATUS}"
    fi
fi

################################################################################
# STEP 4: Configure APEX Admin User
################################################################################
log_info "Step 4: Configuring APEX admin user..."

$SQL_TOOL / as sysdba <<EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;

BEGIN
    APEX_UTIL.SET_WORKSPACE('INTERNAL');
    APEX_UTIL.SET_SECURITY_GROUP_ID(10);

    BEGIN
        APEX_UTIL.REMOVE_USER(p_user_name => '${APEX_ADMIN_USERNAME}');
        DBMS_OUTPUT.PUT_LINE('Removed existing ${APEX_ADMIN_USERNAME} user');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('No existing ${APEX_ADMIN_USERNAME} user');
    END;

    APEX_UTIL.CREATE_USER(
        p_user_name => '${APEX_ADMIN_USERNAME}',
        p_email_address => '${APEX_EMAIL}',
        p_web_password => '${SQL_APEX_PASSWORD}',
        p_developer_privs => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
        p_change_password_on_first_use => 'N'
    );

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('${APEX_ADMIN_USERNAME} user created in INTERNAL workspace');
END;
/

-- Unlock APEX accounts
ALTER USER APEX_PUBLIC_USER ACCOUNT UNLOCK;
ALTER USER APEX_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PASSWORD}";
ALTER USER APEX_PUBLIC_ROUTER ACCOUNT UNLOCK;

BEGIN
    FOR r IN (SELECT username FROM dba_users WHERE username LIKE 'APEX_2%') LOOP
        EXECUTE IMMEDIATE 'ALTER USER ' || r.username || ' ACCOUNT UNLOCK';
    END LOOP;
END;
/

GRANT CREATE SESSION TO APEX_PUBLIC_USER;

EXIT
EOSQL

log_success "APEX admin configured: ${APEX_ADMIN_USERNAME}"

################################################################################
# STEP 5: Create Developer Workspace (if configured)
################################################################################
# Check if any dev workspace settings are configured
if [ -n "$DEV_WORKSPACE" ] || [ -n "$DEV_USERNAME" ] || [ -n "$DEV_EMAIL" ] || [ -n "$DEV_PASSWORD" ]; then
    # Validate all required settings are present
    MISSING_SETTINGS=""
    [ -z "$DEV_WORKSPACE" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_WORKSPACE(oracle_workspace_name)"
    [ -z "$DEV_USERNAME" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_USERNAME(oracle_dev_username)"
    [ -z "$DEV_EMAIL" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_EMAIL(oracle_apex_dev_email)"
    [ -z "$DEV_PASSWORD" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_PASSWORD(oracle_dev_password)"

    if [ -n "$MISSING_SETTINGS" ]; then
        log_error "Step 5: Developer workspace partially configured but missing:${MISSING_SETTINGS}"
        log_error "Add the missing secrets to Bitwarden or set all to empty to skip workspace creation"
        exit 1
    fi

    log_info "Step 5: Creating developer workspace ${DEV_WORKSPACE}..."

    # Create Oracle schema for workspace
    $SQL_TOOL / as sysdba <<EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_user_exists FROM dba_users WHERE username = UPPER('${DEV_WORKSPACE}');

    IF v_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER ${DEV_WORKSPACE} IDENTIFIED BY "${SQL_WORKSPACE_PASSWORD}"';
        EXECUTE IMMEDIATE 'GRANT CONNECT, RESOURCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE VIEW TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE SYNONYM TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE PROCEDURE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE TRIGGER TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE SEQUENCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE TYPE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JOB TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT UNLIMITED TABLESPACE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JAVA SOURCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JAVA CLASS TO ${DEV_WORKSPACE}';
        -- Grant DBMS_CRYPTO for encryption/hashing functions (lib_crypto_pkg, lib_mfa_pkg, etc.)
        EXECUTE IMMEDIATE 'GRANT EXECUTE ON SYS.DBMS_CRYPTO TO ${DEV_WORKSPACE}';
        DBMS_OUTPUT.PUT_LINE('Schema ${DEV_WORKSPACE} created');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Schema ${DEV_WORKSPACE} already exists');
        -- Ensure DBMS_CRYPTO grant exists even if user already exists
        EXECUTE IMMEDIATE 'GRANT EXECUTE ON SYS.DBMS_CRYPTO TO ${DEV_WORKSPACE}';
    END IF;
    COMMIT;
END;
/

EXIT
EOSQL

    # Create APEX workspace and user
    # Based on: https://oracle-base.com/articles/misc/apex-tips-create-and-remove-apex-workspaces-using-the-command-line
    # NOTE: Always recreate workspace to ensure clean state (fixes auth issues)
    $SQL_TOOL / as sysdba <<EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_workspace_id NUMBER;
    v_workspace_exists NUMBER;
BEGIN
    -- Check if workspace already exists
    SELECT COUNT(*) INTO v_workspace_exists
    FROM apex_workspaces
    WHERE workspace = UPPER('${DEV_WORKSPACE}');

    -- If workspace exists, delete it first to ensure clean state
    IF v_workspace_exists > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Removing existing workspace ${DEV_WORKSPACE}...');
        APEX_INSTANCE_ADMIN.REMOVE_WORKSPACE(
            p_workspace         => UPPER('${DEV_WORKSPACE}'),
            p_drop_users        => 'N',
            p_drop_tablespaces  => 'N'
        );
        COMMIT;
        DBMS_OUTPUT.PUT_LINE('Workspace ${DEV_WORKSPACE} removed');
    END IF;

    -- Create fresh workspace
    APEX_INSTANCE_ADMIN.ADD_WORKSPACE(
        p_workspace      => UPPER('${DEV_WORKSPACE}'),
        p_primary_schema => UPPER('${DEV_WORKSPACE}')
    );
    DBMS_OUTPUT.PUT_LINE('Workspace ${DEV_WORKSPACE} created');

    -- Get the new workspace_id
    SELECT workspace_id INTO v_workspace_id
    FROM apex_workspaces
    WHERE workspace = UPPER('${DEV_WORKSPACE}');

    DBMS_OUTPUT.PUT_LINE('Workspace ID: ' || v_workspace_id);

    -- Set workspace context BEFORE creating user
    APEX_UTIL.SET_WORKSPACE(UPPER('${DEV_WORKSPACE}'));
    APEX_UTIL.SET_SECURITY_GROUP_ID(v_workspace_id);

    -- Create developer user with explicit settings
    APEX_UTIL.CREATE_USER(
        p_user_name                    => UPPER('${DEV_USERNAME}'),
        p_email_address                => '${DEV_EMAIL}',
        p_web_password                 => '${SQL_DEV_PASSWORD}',
        p_developer_privs              => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
        p_default_schema               => UPPER('${DEV_WORKSPACE}'),
        p_change_password_on_first_use => 'N',
        p_account_locked               => 'N'
    );

    DBMS_OUTPUT.PUT_LINE('Developer user ${DEV_USERNAME} created');

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Developer workspace setup complete');
END;
/

-- Verify workspace and user status
COLUMN status FORMAT A80
SELECT 'Workspace: ' || workspace || ' (ID: ' || workspace_id || ')' AS status
FROM apex_workspaces WHERE workspace = UPPER('${DEV_WORKSPACE}');

SELECT 'User: ' || user_name || ' | Locked: ' || account_locked || ' | Failed: ' || failed_access_attempts AS status
FROM apex_workspace_apex_users
WHERE workspace_name = UPPER('${DEV_WORKSPACE}') AND user_name = UPPER('${DEV_USERNAME}');

EXIT
EOSQL

    log_success "Developer workspace ${DEV_WORKSPACE} created with user ${DEV_USERNAME}"
else
    log_info "Step 5: No developer workspace configured, skipping..."
fi

################################################################################
# STEP 6: Configure APEX REST Users
################################################################################
log_info "Step 6: Configuring APEX REST users..."

$SQL_TOOL / as sysdba << EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;

-- Create APEX_LISTENER if not exists
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_LISTENER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_LISTENER IDENTIFIED BY "${SQL_APEX_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_LISTENER IDENTIFIED BY "${SQL_APEX_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER updated');
    END IF;
END;
/

-- Create APEX_REST_PUBLIC_USER if not exists
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_REST_PUBLIC_USER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER updated');
    END IF;
END;
/

GRANT CREATE SESSION TO APEX_LISTENER;
GRANT CREATE SESSION TO APEX_REST_PUBLIC_USER;

BEGIN
    EXECUTE IMMEDIATE 'GRANT APEX_LISTENER TO APEX_LISTENER';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'ALTER USER APEX_PUBLIC_USER GRANT CONNECT THROUGH APEX_REST_PUBLIC_USER';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

EXIT
EOSQL

log_success "APEX REST users configured"

################################################################################
# STEP 7: Run Custom Schema Installation (if SQL files present)
################################################################################
SQL_DIR="/opt/oracle/sql"
CUSTOM_SCHEMA_SCRIPT="${SQL_DIR}/install-custom-schema.sh"

if [ -f "$CUSTOM_SCHEMA_SCRIPT" ]; then
    log_info "Step 7: Running custom schema installation..."

    # Copy script to temp location to avoid SELinux mount restrictions
    TEMP_SCRIPT="/tmp/install-custom-schema.sh"
    cp "$CUSTOM_SCHEMA_SCRIPT" "$TEMP_SCRIPT"
    chmod +x "$TEMP_SCRIPT"

    # Export environment variables for the script
    export SQL_TOOL
    export LOADJAVA_CMD
    export ORACLE_HOME="${ORACLE_HOME:-/opt/oracle/product/23ai/dbhomeFree}"
    export ORACLE_SID="${ORACLE_SID:-FREE}"
    export SQL_DIR
    # Export password variables for sync_system_password function
    # Use existing BAW_ variables from docker-compose environment, fallback to SYS_PASSWORD
    export BAW_DB_PASSWORD="${BAW_DB_PASSWORD:-${SYS_PASSWORD}}"
    export DB_PASSWORD="${BAW_DB_PASSWORD:-${SYS_PASSWORD}}"
    # IMPORTANT: These passwords come from docker-compose, don't override!
    # Only use fallbacks if the variable is not already set
    export BAW_WORKSPACE_PASSWORD="${BAW_WORKSPACE_PASSWORD:-${DEV_PASSWORD:-${SYS_PASSWORD}}}"
    export BAW_LIB_PASSWORD="${BAW_LIB_PASSWORD:-${SYS_PASSWORD}}"
    export BAW_LIB_LOG_PASSWORD="${BAW_LIB_LOG_PASSWORD:-${SYS_PASSWORD}}"
    export BAW_WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-CENTRAL}"
    export DB_SERVICE="${DB_SERVICE}"

    log_info "Environment for custom schema:"
    log_info "  ORACLE_SID=$ORACLE_SID"
    log_info "  ORACLE_HOME=$ORACLE_HOME"
    log_info "  BAW_WORKSPACE_SCHEMA=$BAW_WORKSPACE_SCHEMA"
    log_info "  BAW_WORKSPACE_PASSWORD length=${#BAW_WORKSPACE_PASSWORD}"

    if bash "$TEMP_SCRIPT"; then
        log_success "Custom schema installation completed"
    else
        log_warn "Custom schema installation had issues"
    fi

    rm -f "$TEMP_SCRIPT"
else
    log_info "Step 7: No custom schema script found at ${CUSTOM_SCHEMA_SCRIPT}, skipping..."
fi

################################################################################
# INSTALLATION COMPLETE
################################################################################
echo ""
echo "================================================================================"
echo " APEX Database Installation Complete!"
echo "================================================================================"
echo ""
echo " APEX Admin:"
echo "   Workspace: INTERNAL"
echo "   Username:  ${APEX_ADMIN_USERNAME}"
echo "   Password:  [SET]"
echo ""
if [ -n "$DEV_WORKSPACE" ]; then
    echo " Developer Workspace:"
    echo "   Workspace: ${DEV_WORKSPACE}"
    echo "   Username:  ${DEV_USERNAME}"
    echo "   Password:  [SET]"
    echo ""
fi
echo " Next: Start ORDS from apex-oracle-server container"
echo "================================================================================"
echo ""

log_success "APEX database installation complete!"
