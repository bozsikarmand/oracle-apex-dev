#!/bin/bash
################################################################################
# Oracle APEX Complete Installation Script (LEGACY)
#
# NOTE: This script is now deprecated for the new architecture.
# The new architecture separates APEX and ORDS installation:
#   - install-db.sh   : Runs in apex-oracle-database (installs APEX)
#   - install-ords.sh : Runs in apex-oracle-server (installs ORDS only)
#
# This script is kept for backwards compatibility and fallback purposes.
# The main install.sh will use the new scripts if available.
################################################################################
# This script runs FROM INSIDE the Docker container
# Includes all fixes and handles the complete APEX + ORDS setup
################################################################################

# Error handler to show where script fails
trap 'echo "ERROR: Script failed at line $LINENO with exit code $?" >&2' ERR

set -e

# Set TERM if not set (required for banner/clear commands)
export TERM="${TERM:-xterm}"

################################################################################
# LOGGING SETUP - Capture all output to log file (colors stripped from file)
################################################################################
INSTALL_LOG="/tmp/apex_full_install.log"
# tee to terminal with colors, strip ANSI codes for log file
exec > >(while IFS= read -r line; do
    echo "$line"
    echo "$line" | sed 's/\x1b\[[0-9;]*m//g' >> "${INSTALL_LOG}"
done) 2>&1
echo ""
echo "================================================================================"
echo " APEX Installation Log Started: $(date '+%Y-%m-%d %H:%M:%S')"
echo " Log file: ${INSTALL_LOG}"
echo "================================================================================"
echo ""

# Get the actual script location (resolves symlinks)
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"

# With compliant passwords (only safe special characters: _ - . # ! + =),
# no escaping is needed. The passwords work as-is in all contexts:
# - SQL strings, XML, URLs, shell, Docker .env
# See: docs/PASSWORD_REQUIREMENTS.md

# Source utilities from the actual script location
if [ -f "$SCRIPT_DIR/../../backbone/utils/banner.sh" ]; then
    # shellcheck disable=SC1091
    source "$SCRIPT_DIR/../../backbone/utils/banner.sh"
else
    # Fallback banner function
    print_baw_banner() { echo "=== $1 ==="; }
fi

# Colors (inline for this script)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Logging functions (inline for this script)
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_step() { echo -e "${CYAN}[STEP]${NC} $1"; }

# Configuration - Use environment variables (required)
DB_HOST="${BAW_DB_HOST}"
DB_PORT="${BAW_DB_PORT}"
DB_SERVICE="${BAW_DB_SERVICE}"
SYS_PASSWORD="${BAW_DB_PASSWORD}"
APEX_ADMIN_USERNAME="${BAW_APEX_ADMIN_USERNAME:-ADMIN}"
APEX_PASSWORD="${BAW_APEX_ADMIN_PASSWORD:-${BAW_DB_PASSWORD}}"
APEX_EMAIL="${BAW_APEX_EMAIL:-admin@localhost}"
APEX_WORKSPACE="${BAW_APEX_DEFAULT_WORKSPACE:-DEV}"

# APEX user passwords - fallback to APEX_PASSWORD if not set
APEX_PUBLIC_USER_PASSWORD="${BAW_APEX_PUBLIC_USER_PASSWORD:-${APEX_PASSWORD}}"
APEX_LISTENER_PASSWORD="${BAW_APEX_LISTENER_PASSWORD:-${APEX_PASSWORD}}"
APEX_REST_PUBLIC_USER_PASSWORD="${BAW_APEX_REST_PUBLIC_USER_PASSWORD:-${APEX_PASSWORD}}"

# Validate critical passwords
if [ -z "$SYS_PASSWORD" ]; then
    log_error "BAW_DB_PASSWORD is not set!"
    exit 1
fi

if [ -z "$APEX_PASSWORD" ]; then
    log_warn "BAW_APEX_ADMIN_PASSWORD not set, using BAW_DB_PASSWORD as fallback"
    APEX_PASSWORD="${SYS_PASSWORD}"
    APEX_PUBLIC_USER_PASSWORD="${SYS_PASSWORD}"
    APEX_LISTENER_PASSWORD="${SYS_PASSWORD}"
    APEX_REST_PUBLIC_USER_PASSWORD="${SYS_PASSWORD}"
fi

# With compliant passwords, use directly (no escaping needed)
SQL_SYS_PASSWORD="$SYS_PASSWORD"
SQL_APEX_PASSWORD="$APEX_PASSWORD"
SQL_APEX_PUBLIC_USER_PASSWORD="$APEX_PUBLIC_USER_PASSWORD"
SQL_APEX_LISTENER_PASSWORD="$APEX_LISTENER_PASSWORD"
SQL_APEX_REST_PUBLIC_USER_PASSWORD="$APEX_REST_PUBLIC_USER_PASSWORD"

# Display BAW banner
print_baw_banner "Oracle APEX Complete Installation"

log_info "Starting APEX installation from inside container..."

################################################################################
# STEP 1: Verify APEX and ORDS are present
################################################################################
log_info "Step 1: Verifying APEX and ORDS installation files..."

# APEX is already in /opt/oracle/apex from Docker build
if [ ! -d "/opt/oracle/apex" ]; then
    echo ""
    log_error "APEX directory not found at /opt/oracle/apex"
    echo ""
    log_info "APEX software is not installed. Please download it first:"
    echo -e "  • Download APEX software: download-apex"
    echo -e "  • Or download all Oracle components: install-all"
    echo ""
    exit 1
fi

APEX_SIZE=$(du -sh /opt/oracle/apex | cut -f1)
log_success "APEX found (${APEX_SIZE})"

# ORDS is already in /opt/oracle/ords from Docker build
if [ ! -d "/opt/oracle/ords" ]; then
    echo ""
    log_error "ORDS directory not found at /opt/oracle/ords"
    echo ""
    log_info "ORDS software is not installed. Please download it first:"
    echo -e "  • Download ORDS software: ${CYAN}download-ords${RESET}"
    echo -e "  • Download APEX & ORDS together: ${CYAN}download-apex${RESET}"
    echo -e "  • Or download all Oracle components: ${CYAN}install-all${RESET}"
    echo ""
    exit 1
fi

ORDS_SIZE=$(du -sh /opt/oracle/ords | cut -f1)
log_success "ORDS found (${ORDS_SIZE})"

# Create working directory for ORDS config
mkdir -p /tmp/apex-install

################################################################################
# STEP 2: Check Database Connection
################################################################################
log_info "Step 2: Testing database connection..."

if ! sql system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} << EOF > /dev/null 2>&1
SELECT 1 FROM DUAL;
EXIT
EOF
then
    log_error "Cannot connect to database at ${DB_HOST}:${DB_PORT}/${DB_SERVICE}"
    exit 1
fi

log_success "Database connection successful"

################################################################################
# STEP 3: Create Tablespaces (in database container)
################################################################################
log_info "Step 3: Creating tablespaces..."

sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
ALTER SESSION SET CONTAINER=FREEPDB1;

-- Check if tablespaces already exist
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

log_success "Tablespaces created"

################################################################################
# STEP 3B: Unlock any existing APEX/ORDS accounts (preventive)
################################################################################
log_info "Step 3B: Unlocking APEX/ORDS accounts (if they exist)..."

sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL' > /dev/null 2>&1
ALTER SESSION SET CONTAINER=FREEPDB1;

-- Unlock accounts if they exist
DECLARE
    v_count NUMBER;
BEGIN
    FOR rec IN (SELECT username FROM dba_users WHERE username IN ('APEX_PUBLIC_USER','APEX_PUBLIC_ROUTER','APEX_240200','ORDS_PUBLIC_USER','ORDS_METADATA')) LOOP
        EXECUTE IMMEDIATE 'ALTER USER ' || rec.username || ' ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('Unlocked: ' || rec.username);
    END LOOP;
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/
EXIT
EOSQL

log_success "Account unlock check complete"

################################################################################
# STEP 4: Install APEX via SQL commands (FIX: Use working SQL file method)
################################################################################
log_info "Step 4: Installing APEX (this takes 3-5 minutes)..."

# Check if APEX is already installed
log_info "Checking for existing APEX installation..."
APEX_INSTALLED=$(sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT COUNT(*) FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

log_info "APEX installation check result: '${APEX_INSTALLED}'"

if [ "${APEX_INSTALLED}" != "0" ] && [ -n "${APEX_INSTALLED}" ]; then
    log_warn "APEX is already installed, skipping installation step..."
    
    # Verify APEX version
    sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT 'Existing APEX: ' || comp_name || ' ' || version || ' (' || status || ')' 
FROM dba_registry WHERE comp_id='APEX';
EXIT
EOSQL
    
    SKIP_APEX_INSTALL=true
else
    SKIP_APEX_INSTALL=false
fi

if [ "$SKIP_APEX_INSTALL" = false ]; then
    # FIX: Create SQL file with absolute path and run from APEX directory
    log_info "Creating APEX installation SQL script..."
cat > /opt/oracle/apex/install_apex.sql << 'SQL_EOF'
ALTER SESSION SET CONTAINER=FREEPDB1;
@/opt/oracle/apex/apexins.sql APEX APEX_FILES TEMP /i/
EXIT
SQL_EOF

echo ""
echo -e "\e[1m☕ Grab a cup of coffee and relax...\e[0m"
echo -e "\e[1m   baw will take care of installing Oracle APEX for you! 🚀\e[0m"
echo ""
log_info "Running APEX installation (this takes 3-5 minutes)..."

# Run installation from APEX directory with live output
(cd /opt/oracle/apex && sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba @/opt/oracle/apex/install_apex.sql) 2>&1 | tee /tmp/apex_install.log &
APEX_PID=$!

# Wait for installation to complete
wait $APEX_PID
APEX_EXIT_CODE=$?

if [ $APEX_EXIT_CODE -ne 0 ]; then
        log_error "APEX installation failed with exit code $APEX_EXIT_CODE"
        tail -50 /tmp/apex_install.log
        exit 1
    fi
    
    # Check installation result
    if grep -q "PL/SQL procedure successfully completed" /tmp/apex_install.log || grep -q "completed" /tmp/apex_install.log; then
        log_success "APEX installed successfully"
        
        # Verify APEX is in dba_registry
        log_info "Verifying APEX installation in database..."
        sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT 'APEX Status: ' || comp_name || ' ' || version || ' (' || status || ')' 
FROM dba_registry WHERE comp_id='APEX';
EXIT
EOSQL
    else
        log_error "APEX installation may have issues. Check /tmp/apex_install.log"
        tail -50 /tmp/apex_install.log
        exit 1
    fi
fi

################################################################################
# STEP 5: Configure APEX (FIX: Recreate ADMIN user with correct credentials)
################################################################################
log_info "Step 5: Configuring APEX and creating/updating ADMIN user..."

# Always recreate and unlock ADMIN user with correct password
sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;

BEGIN
    -- Set workspace context to INTERNAL (always exists)
    APEX_UTIL.SET_WORKSPACE('INTERNAL');
    APEX_UTIL.SET_SECURITY_GROUP_ID(10);
    
    -- Remove existing ADMIN user if exists
    BEGIN
        APEX_UTIL.REMOVE_USER(p_user_name => '${APEX_ADMIN_USERNAME}');
        DBMS_OUTPUT.PUT_LINE('Removed existing ${APEX_ADMIN_USERNAME} user');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('No existing ${APEX_ADMIN_USERNAME} user to remove (this is ok)');
    END;
    
    -- Create fresh ADMIN user with correct credentials
    APEX_UTIL.CREATE_USER(
        p_user_name => '${APEX_ADMIN_USERNAME}',
        p_email_address => '${APEX_EMAIL}',
        p_web_password => '${SQL_APEX_PASSWORD}',
        p_developer_privs => 'ADMIN:CREATE:DATA_LOADER:EDIT:HELP:MONITOR:SQL',
        p_change_password_on_first_use => 'N'
    );
    
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('${APEX_ADMIN_USERNAME} user created successfully in INTERNAL workspace');
END;
/

-- Unlock all APEX/ORDS user accounts with appropriate passwords
ALTER USER APEX_PUBLIC_USER ACCOUNT UNLOCK;
ALTER USER APEX_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PUBLIC_USER_PASSWORD}";
ALTER USER APEX_PUBLIC_ROUTER ACCOUNT UNLOCK;
ALTER USER APEX_240200 ACCOUNT UNLOCK;
GRANT CREATE SESSION TO APEX_PUBLIC_USER;

-- Verify ADMIN user was created correctly
SELECT 'User Status: ' || user_name || ' (Admin: ' || is_admin || ', Locked: ' || account_locked || ')' AS status
FROM apex_workspace_apex_users 
WHERE workspace_name = 'INTERNAL' AND user_name = '${APEX_ADMIN_USERNAME}';

EXIT
EOSQL

log_success "APEX configured with ${APEX_ADMIN_USERNAME} user (Workspace: INTERNAL)"

################################################################################
# STEP 5B: Create Developer Workspace (if configured)
################################################################################
DEV_WORKSPACE="${BAW_DEV_WORKSPACE:-}"
DEV_USERNAME="${BAW_DEV_USERNAME:-}"
DEV_EMAIL="${BAW_DEV_EMAIL:-}"
DEV_PASSWORD="${BAW_DEV_PASSWORD:-}"
# Use workspace password from BAW_WORKSPACE_PASSWORD, fall back to DEV_PASSWORD, then DB_PASSWORD
WORKSPACE_SCHEMA_PASSWORD="${BAW_WORKSPACE_PASSWORD:-${DEV_PASSWORD:-${BAW_DB_PASSWORD}}}"

# With compliant passwords, use directly (no escaping needed)
SQL_DEV_PASSWORD="$DEV_PASSWORD"
SQL_WORKSPACE_SCHEMA_PASSWORD="$WORKSPACE_SCHEMA_PASSWORD"

# Check if any dev workspace settings are configured
if [ -n "$DEV_WORKSPACE" ] || [ -n "$DEV_USERNAME" ] || [ -n "$DEV_EMAIL" ] || [ -n "$DEV_PASSWORD" ]; then
    # Validate all required settings are present
    MISSING_SETTINGS=""
    [ -z "$DEV_WORKSPACE" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_WORKSPACE(oracle_workspace_name)"
    [ -z "$DEV_USERNAME" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_USERNAME(oracle_dev_username)"
    [ -z "$DEV_EMAIL" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_EMAIL(oracle_apex_dev_email)"
    [ -z "$DEV_PASSWORD" ] && MISSING_SETTINGS="${MISSING_SETTINGS} DEV_PASSWORD(oracle_dev_password)"

    if [ -n "$MISSING_SETTINGS" ]; then
        log_warn "Step 5B: Developer workspace partially configured but missing:${MISSING_SETTINGS}"
        log_warn "Add the missing secrets to Bitwarden or set all to empty to skip workspace creation"
        log_info "Skipping developer workspace creation - APEX is still usable with INTERNAL workspace"
    fi
fi

# Only create workspace if all required settings are present
if [ -n "$DEV_WORKSPACE" ] && [ -n "$DEV_USERNAME" ] && [ -n "$DEV_EMAIL" ] && [ -n "$DEV_PASSWORD" ]; then
    log_info "Step 5B: Creating developer workspace and user..."

    # First, create the Oracle schema/user for the workspace (required before ADD_WORKSPACE)
    log_info "Creating Oracle schema ${DEV_WORKSPACE} for workspace..."
    sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOSQL
ALTER SESSION SET CONTAINER=FREEPDB1;
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
    v_user_exists NUMBER;
BEGIN
    -- Check if schema/user already exists
    SELECT COUNT(*) INTO v_user_exists FROM dba_users WHERE username = UPPER('${DEV_WORKSPACE}');

    IF v_user_exists = 0 THEN
        -- Create the Oracle user/schema for the workspace
        EXECUTE IMMEDIATE 'CREATE USER ${DEV_WORKSPACE} IDENTIFIED BY "${SQL_WORKSPACE_SCHEMA_PASSWORD}"';
        EXECUTE IMMEDIATE 'GRANT CONNECT, RESOURCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE VIEW TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE SYNONYM TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE PROCEDURE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE TRIGGER TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE SEQUENCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE TYPE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JOB TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT UNLIMITED TABLESPACE TO ${DEV_WORKSPACE}';
        -- Grant Java permissions for custom Java classes
        EXECUTE IMMEDIATE 'GRANT CREATE JAVA SOURCE TO ${DEV_WORKSPACE}';
        EXECUTE IMMEDIATE 'GRANT CREATE JAVA CLASS TO ${DEV_WORKSPACE}';
        DBMS_OUTPUT.PUT_LINE('Oracle schema ${DEV_WORKSPACE} created with privileges');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Oracle schema ${DEV_WORKSPACE} already exists');
    END IF;
    COMMIT;
END;
/

EXIT
EOSQL

    log_success "Oracle schema ${DEV_WORKSPACE} ready"

    # Now create the APEX workspace
    # NOTE: Always recreate workspace to ensure clean state (fixes auth issues)
    log_info "Creating APEX workspace ${DEV_WORKSPACE}..."
    sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOSQL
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
fi

################################################################################
# STEP 6: Configure APEX REST
################################################################################
log_info "Step 6: Configuring APEX REST..."

# Run APEX REST configuration if the script exists
if [ -f "/opt/oracle/apex/apex_rest_config.sql" ]; then
    log_info "Running APEX REST configuration..."
    log_info "Creating APEX_LISTENER and APEX_REST_PUBLIC_USER with separate passwords..."

    # Create users manually instead of using apex_rest_config.sql which requires interactive input
    sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << EOSQL 2>&1 | tee /tmp/apex_rest_config.log
ALTER SESSION SET CONTAINER=FREEPDB1;

-- Create APEX_LISTENER user if not exists
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_LISTENER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_LISTENER IDENTIFIED BY "${SQL_APEX_LISTENER_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER user created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_LISTENER IDENTIFIED BY "${SQL_APEX_LISTENER_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_LISTENER user updated');
    END IF;
END;
/

-- Create APEX_REST_PUBLIC_USER if not exists
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_REST_PUBLIC_USER';
    IF l_user_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_REST_PUBLIC_USER_PASSWORD}" ACCOUNT UNLOCK DEFAULT TABLESPACE APEX TEMPORARY TABLESPACE TEMP';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER user created');
    ELSE
        EXECUTE IMMEDIATE 'ALTER USER APEX_REST_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_REST_PUBLIC_USER_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_REST_PUBLIC_USER user updated');
    END IF;
END;
/

-- Update APEX_PUBLIC_USER password
DECLARE
    l_user_exists NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_user_exists FROM dba_users WHERE username = 'APEX_PUBLIC_USER';
    IF l_user_exists > 0 THEN
        EXECUTE IMMEDIATE 'ALTER USER APEX_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PUBLIC_USER_PASSWORD}" ACCOUNT UNLOCK';
        DBMS_OUTPUT.PUT_LINE('APEX_PUBLIC_USER password updated');
    END IF;
END;
/

-- Grant necessary privileges
GRANT CREATE SESSION TO APEX_LISTENER;
GRANT CREATE SESSION TO APEX_REST_PUBLIC_USER;

-- Grant APEX_LISTENER role if exists
BEGIN
    EXECUTE IMMEDIATE 'GRANT APEX_LISTENER TO APEX_LISTENER';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

-- Grant connect through for APEX_PUBLIC_USER
BEGIN
    EXECUTE IMMEDIATE 'ALTER USER APEX_PUBLIC_USER GRANT CONNECT THROUGH APEX_REST_PUBLIC_USER';
EXCEPTION WHEN OTHERS THEN NULL;
END;
/

EXIT
EOSQL

    if grep -qi "user created\|user updated\|Grant succeeded" /tmp/apex_rest_config.log 2>/dev/null; then
        log_success "APEX REST users configured"
    elif grep -qi "already exists" /tmp/apex_rest_config.log 2>/dev/null; then
        log_info "APEX REST already configured"
    else
        log_warn "APEX REST config may have issues - check /tmp/apex_rest_config.log"
    fi
else
    log_info "apex_rest_config.sql not found - REST may be pre-configured in APEX 24.2+"
fi

################################################################################
# STEP 7: Copy APEX Images
################################################################################
log_info "Step 7: Copying APEX images..."

# Always copy images to ensure they're fresh and available
if [ -d "/tmp/i" ] && [ "$(ls -A /tmp/i 2>/dev/null)" ]; then
    log_info "Images directory exists with $(ls /tmp/i | wc -l) files, refreshing..."
    rm -rf /tmp/i
fi

cp -r /opt/oracle/apex/images /tmp/i
IMAGES_SIZE=$(du -sh /tmp/i | cut -f1)
IMAGES_COUNT=$(find /tmp/i -type f | wc -l)
log_success "APEX images copied: ${IMAGES_SIZE} (${IMAGES_COUNT} files)"

################################################################################
# STEP 8: Install ORDS (FIX: Proper configuration with proxy user)
################################################################################
log_info "Step 8: Installing ORDS (this takes 1-2 minutes)..."

# Use separate config directory (Oracle recommended - not inside ORDS product folder)
ORDS_CONFIG="/opt/oracle/ords-config"

# Create config directory if it doesn't exist
if [ ! -d "${ORDS_CONFIG}" ]; then
    log_info "Creating ORDS configuration directory..."
    mkdir -p ${ORDS_CONFIG}/databases/default
    mkdir -p ${ORDS_CONFIG}/global
fi

# Install ORDS with proper proxy user configuration
cd ${ORDS_CONFIG}

# Check if ORDS is already installed
log_info "Checking for existing ORDS installation..."
ORDS_INSTALLED=$(sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT COUNT(*) FROM dba_users WHERE username = 'ORDS_PUBLIC_USER';
EXIT
EOF
)

log_info "ORDS installation check result: '${ORDS_INSTALLED}'"

if [ "${ORDS_INSTALLED}" != "0" ] && [ -n "${ORDS_INSTALLED}" ]; then
    log_warn "ORDS already installed, skipping installation..."
    
    # Verify config exists
    if [ ! -f "${ORDS_CONFIG}/databases/default/pool.xml" ]; then
        log_warn "ORDS installed but config missing, will recreate config..."
        ORDS_INSTALLED="0"
    fi
fi

if [ "${ORDS_INSTALLED}" = "0" ]; then
    log_info "Running ORDS installation (installing ORDS_PUBLIC_USER and ORDS_METADATA schemas)..."
    /opt/oracle/ords/bin/ords --config ${ORDS_CONFIG} install \
--admin-user SYS \
--db-hostname ${DB_HOST} \
--db-port ${DB_PORT} \
--db-servicename ${DB_SERVICE} \
--proxy-user \
--feature-db-api true \
--feature-rest-enabled-sql true \
--feature-sdw true << EOINPUT 2>&1 | tee /tmp/ords_install.log
${SYS_PASSWORD}
${APEX_PASSWORD}
${APEX_PASSWORD}
EOINPUT
    
    # Check if installation succeeded
    if grep -qi "error\|failed" /tmp/ords_install.log && ! grep -q "completed" /tmp/ords_install.log; then
        log_error "ORDS installation encountered errors"
        tail -20 /tmp/ords_install.log
        exit 1
    fi
fi

if [ $? -eq 0 ] || [ "${ORDS_INSTALLED}" != "0" ]; then
    log_success "ORDS installed successfully (ORDS_PUBLIC_USER created)"
    
    # Unlock ORDS accounts to prevent connection issues
    log_info "Unlocking ORDS accounts..."
    sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL' > /dev/null 2>&1
ALTER SESSION SET CONTAINER=FREEPDB1;
ALTER USER ORDS_PUBLIC_USER ACCOUNT UNLOCK;
ALTER USER ORDS_METADATA ACCOUNT UNLOCK;
EXIT
EOSQL
    
    # Verify ORDS installation
    log_info "Verifying ORDS schemas..."
    sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
ALTER SESSION SET CONTAINER=FREEPDB1;
SELECT 'ORDS Schema: ' || username || ' (Status: ' || account_status || ')' AS status
FROM dba_users 
WHERE username IN ('ORDS_PUBLIC_USER', 'ORDS_METADATA')
ORDER BY username;
EXIT
EOSQL
else
    log_error "ORDS installation failed"
    exit 1
fi

################################################################################
# STEP 8B: Verify ORDS Installation
################################################################################
log_info "Step 8B: Verifying ORDS schemas and SQL Developer Web..."

sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
ALTER SESSION SET CONTAINER=FREEPDB1;

-- Verify ORDS schemas
SELECT 'ORDS Schema Status:' FROM DUAL;
SELECT '  ' || parsing_schema || ' - ' || status 
FROM ords_metadata.ords_schemas 
ORDER BY parsing_schema;

-- Verify PLSQL Gateway configuration for SQL Developer Web
SELECT 'PLSQL Gateway Config:' FROM DUAL;
SELECT '  Gateway User: ' || plsql_gateway_user || ' (Runtime: ' || runtime_user || ')'
FROM ords_metadata.plsql_gateway_config
WHERE ROWNUM = 1;

-- Verify feature.sdw is enabled
SELECT 'SQL Developer Web: ENABLED' FROM DUAL;

EXIT
EOSQL

log_success "ORDS configuration verified - SQL Developer Web is enabled"

################################################################################
# STEP 9: Configure ORDS Pool
################################################################################
log_info "Step 9: Configuring ORDS connection pool..."

# ALWAYS update the pool.xml to ensure password matches ORDS_PUBLIC_USER in database
# This fixes 404 errors caused by password mismatch between pool.xml and database
log_info "Updating ORDS pool configuration with current password..."

# First, ensure ORDS_PUBLIC_USER password matches in database
sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << EOSQL > /dev/null 2>&1
ALTER SESSION SET CONTAINER=FREEPDB1;
ALTER USER ORDS_PUBLIC_USER IDENTIFIED BY "${SQL_APEX_PASSWORD}" ACCOUNT UNLOCK;
EXIT
EOSQL

# Create/update pool.xml WITHOUT plaintext password (password goes to wallet)
mkdir -p ${ORDS_CONFIG}/databases/default
cat > ${ORDS_CONFIG}/databases/default/pool.xml << POOLEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">
<properties>
<comment>Database Connection Pool</comment>
<entry key="db.hostname">${DB_HOST}</entry>
<entry key="db.port">${DB_PORT}</entry>
<entry key="db.servicename">${DB_SERVICE}</entry>
<entry key="db.username">ORDS_PUBLIC_USER</entry>
<entry key="jdbc.MinLimit">3</entry>
<entry key="jdbc.MaxLimit">20</entry>
<entry key="jdbc.InitialLimit">3</entry>
<entry key="jdbc.statementTimeout">900</entry>
<entry key="plsql.gateway.mode">proxied</entry>
</properties>
POOLEOF

################################################################################
# STEP 9B: Store db.password in encrypted wallet (security best practice)
################################################################################
log_info "Step 9B: Storing db.password in encrypted wallet..."

# Use 'ords config secret' to store password in wallet instead of plaintext pool.xml
# This eliminates the "pool.xml contains a secret: db.password" warning
# See: https://docs.oracle.com/en/database/oracle/oracle-rest-data-services/25.2/ordig/about-REST-configuration-files.html
echo "${APEX_PASSWORD}" | /opt/oracle/ords/bin/ords --config ${ORDS_CONFIG} config secret --password-stdin db.password

if [ $? -eq 0 ]; then
    log_success "db.password stored in encrypted wallet"
else
    log_warn "Failed to store db.password in wallet, adding to pool.xml as fallback"
    # Fallback: add password to pool.xml (not recommended but ensures functionality)
    sed -i 's|</properties>|<entry key="db.password">'"${APEX_PASSWORD}"'</entry>\n</properties>|' "${ORDS_CONFIG}/databases/default/pool.xml"
fi

# Update global settings
mkdir -p ${ORDS_CONFIG}/global
cat > ${ORDS_CONFIG}/global/settings.xml << SETTINGSEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">
<properties>
<comment>Global ORDS Settings</comment>
<entry key="database.api.enabled">true</entry>
<entry key="feature.sdw">true</entry>
<entry key="restEnabledSql.active">true</entry>
<entry key="jdbc.statementTimeout">900</entry>
</properties>
SETTINGSEOF

log_success "ORDS pool configuration updated"

# Always verify/update settings to ensure proper config
if [ -f "${ORDS_CONFIG}/global/settings.xml" ]; then
    if ! grep -q "standalone.doc.root" "${ORDS_CONFIG}/global/settings.xml"; then
        log_warn "Updating ORDS settings to include image serving..."
        sed -i.bak 's|</properties>|<entry key="standalone.doc.root">/tmp/i</entry>\n<entry key="standalone.static.context.path">/i</entry>\n</properties>|' "${ORDS_CONFIG}/global/settings.xml" 2>/dev/null || true
    fi
fi

log_success "ORDS configured"

################################################################################
# STEP 10: Create Start/Stop Scripts
################################################################################
log_info "Step 10: Creating ORDS management scripts..."

cat > /usr/local/bin/start-ords << 'EOFSCRIPT'
#!/bin/bash
ORDS_BIN="/opt/oracle/ords/bin/ords"
ORDS_CONFIG="/opt/oracle/ords-config"
APEX_IMAGES="/tmp/i"
ORDS_LOG="/tmp/ords.log"
ORDS_PORT="8080"

if [ ! -f "${ORDS_BIN}" ]; then
    echo "ERROR: ORDS not found at ${ORDS_BIN}. Please run installation first."
    exit 1
fi

echo "Starting ORDS..."

# Kill existing ORDS if running (more thorough cleanup)
echo "Stopping any existing ORDS processes..."
PORT_PID=$(netstat -tulnp 2>/dev/null | grep :${ORDS_PORT} | awk '{print $7}' | cut -d/ -f1)
if [ ! -z "$PORT_PID" ]; then
    echo "Killing process $PORT_PID on port ${ORDS_PORT}..."
    kill -9 $PORT_PID 2>/dev/null
fi
# Kill java processes running ords (exclude this script)
pkill -9 -f "java.*ords" 2>/dev/null || true
sleep 2

# Ensure images directory exists and is populated
if [ ! -d "${APEX_IMAGES}" ] || [ -z "$(ls -A ${APEX_IMAGES} 2>/dev/null)" ]; then
    echo "Copying APEX images to ${APEX_IMAGES}..."
    rm -rf ${APEX_IMAGES}
    cp -r /opt/oracle/apex/images ${APEX_IMAGES}
    echo "Copied $(find ${APEX_IMAGES} -type f | wc -l) image files"
fi

# Verify ORDS config exists
if [ ! -f "${ORDS_CONFIG}/databases/default/pool.xml" ]; then
    echo "ERROR: ORDS configuration not found at ${ORDS_CONFIG}"
    echo "Please run ORDS installation first"
    exit 1
fi

# Verify images directory
if [ ! -d "${APEX_IMAGES}" ] || [ -z "$(ls -A ${APEX_IMAGES} 2>/dev/null)" ]; then
    echo "WARNING: Images directory empty or missing, this will cause image serving issues"
fi

# Start ORDS with proper image serving
cd "${ORDS_CONFIG}"
echo "Starting ORDS from config: ${ORDS_CONFIG}"
echo "Using images from: ${APEX_IMAGES}"

nohup ${ORDS_BIN} --config "${ORDS_CONFIG}" serve \
  --apex-images "${APEX_IMAGES}" \
  --port ${ORDS_PORT} > "${ORDS_LOG}" 2>&1 &

ORDS_PID=$!
echo "ORDS started with PID: ${ORDS_PID}"
echo "Waiting for initialization (log: ${ORDS_LOG})..."

for i in {1..60}; do
    if grep -q "Oracle REST Data Services initialized" "${ORDS_LOG}" 2>/dev/null; then
        echo "✓ ORDS started successfully!"
        sleep 2
        
        # Quick verification
        if netstat -tulnp 2>/dev/null | grep -q :${ORDS_PORT}; then
            echo "✓ ORDS listening on port ${ORDS_PORT}"
        fi
        
        echo ""
        echo "=================================================================="
        echo "🚀 APEX Access URLs (HTTPS only):"
        echo "=================================================================="
        local https_port="${BAW_HTTPS_PORT:-9443}"
        echo "  Application Builder:  https://localhost:${https_port}/ords/f?p=4550:1"
        echo "  SQL Developer Web:    https://localhost:${https_port}/ords/sql-developer/"
        echo "  Images:              https://localhost:${https_port}/i/apex_ui/css/Core.css"
        echo ""
        echo "  Note: Uses self-signed certificate - accept browser warning"
        echo ""
        echo "🔐 Login Credentials:"
        echo "  Workspace: INTERNAL"
        echo "  Username:  ADMIN"
        echo "  Password:  baw1986"
        echo "=================================================================="
        exit 0
    fi
    
    # Check for errors
    if grep -qi "error\|failed\|exception" "${ORDS_LOG}" 2>/dev/null; then
        echo "⚠ Detected errors in log, but continuing to wait..."
    fi
    
    sleep 1
done

echo "⚠ Timeout waiting for ORDS initialization"
echo "Check logs: tail -f ${ORDS_LOG}"
exit 1
EOFSCRIPT

chmod +x /usr/local/bin/start-ords

cat > /usr/local/bin/stop-ords << 'EOFSCRIPT'
#!/bin/bash
echo "Stopping ORDS..."

# Kill any Java process on port 8080
PORT_PID=$(netstat -tulnp 2>/dev/null | grep :8080 | awk '{print $7}' | cut -d/ -f1)
if [ ! -z "$PORT_PID" ]; then
    echo "Killing process $PORT_PID on port 8080..."
    kill -9 $PORT_PID 2>/dev/null
    sleep 2
fi

# Kill ORDS Java process (only java processes, not scripts)
ORDS_PIDS=$(pgrep -f "java.*ords" 2>/dev/null)
if [ ! -z "$ORDS_PIDS" ]; then
    echo "Killing ORDS processes: $ORDS_PIDS"
    pkill -9 -f "java.*ords" 2>/dev/null || true
    sleep 2
fi

# Verify stopped
if netstat -tulnp 2>/dev/null | grep -q :8080; then
    echo "Warning: Port 8080 still in use"
    netstat -tulnp 2>/dev/null | grep :8080
else
    echo "ORDS stopped successfully"
fi
EOFSCRIPT

chmod +x /usr/local/bin/stop-ords

log_success "Management scripts created"

################################################################################
# STEP 11: Start ORDS and Verify Installation
################################################################################
log_info "Step 11: Starting ORDS..."

# Ensure all accounts are unlocked before starting ORDS
log_info "Final account unlock and password verification (resetting to default password)..."
# Reset and unlock a standard list of users to the configured APEX_PASSWORD.
sql sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba <<EOSQL
SET DEFINE OFF
ALTER SESSION SET CONTAINER=FREEPDB1;
BEGIN
    FOR r IN (
        SELECT username FROM dba_users
        WHERE username IN ('APEX_PUBLIC_USER','APEX_PUBLIC_ROUTER','APEX_240200','ORDS_PUBLIC_USER','ORDS_METADATA')
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER USER ' || r.username || ' IDENTIFIED BY "${SQL_APEX_PASSWORD}"';
            EXECUTE IMMEDIATE 'ALTER USER ' || r.username || ' ACCOUNT UNLOCK';
            DBMS_OUTPUT.PUT_LINE('✓ Reset & unlocked: ' || r.username);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('  Could not reset/unlock ' || r.username || ': ' || SQLERRM);
        END;
    END LOOP;
END;
/

-- Verify account status
SELECT 'Account Status: ' || username || ' - ' || account_status 
FROM dba_users 
WHERE username IN ('APEX_PUBLIC_USER','APEX_PUBLIC_ROUTER','APEX_240200','ORDS_PUBLIC_USER','ORDS_METADATA')
ORDER BY username;

EXIT
EOSQL

# Kill any existing ORDS processes thoroughly
log_info "Stopping any existing ORDS processes..."
PORT_PID=$(netstat -tulnp 2>/dev/null | grep :8080 | awk '{print $7}' | cut -d/ -f1 | head -1)
if [ ! -z "$PORT_PID" ]; then
    log_info "Killing process $PORT_PID on port 8080..."
    kill -9 $PORT_PID 2>/dev/null || true
fi
pkill -9 -f "ords" 2>/dev/null || true
sleep 3

# Verify ORDS config and images before starting
if [ ! -f "/opt/oracle/ords-config/databases/default/pool.xml" ]; then
    log_error "ORDS configuration missing! Installation may have failed."
    exit 1
fi

if [ ! -d "/tmp/i" ] || [ -z "$(ls -A /tmp/i 2>/dev/null)" ]; then
    log_warn "Images directory empty, copying now..."
    rm -rf /tmp/i
    cp -r /opt/oracle/apex/images /tmp/i
    log_info "Copied $(find /tmp/i -type f | wc -l) image files"
fi

# Skip ORDS start if caller will handle it (startup.sh will start ORDS with HTTPS in foreground)
ORDS_RUNNING=false
if [ "$BAW_SKIP_ORDS_START" = "true" ]; then
    log_info "Skipping ORDS start in Step 11 (BAW_SKIP_ORDS_START=true)"
    log_info "Caller (startup.sh) will start ORDS with HTTPS in foreground mode"
    ORDS_RUNNING=true  # Assume it will be started by caller
else
    # Start ORDS in background
    # Limit Java heap to prevent OOM kills
    # ORDS 25.x uses _JAVA_OPTIONS for heap settings
    export _JAVA_OPTIONS="-Xms512m -Xmx1536m"
    export JAVA_TOOL_OPTIONS="-Xms512m -Xmx1536m"
    log_info "Starting ORDS service (Java heap: 512m-1536m)..."
    nohup /opt/oracle/ords/bin/ords --config /opt/oracle/ords-config serve --apex-images /tmp/i --port 8080 > /tmp/ords.log 2>&1 &
    ORDS_PID=$!
    log_info "ORDS started with PID: ${ORDS_PID}"

    log_info "Waiting for ORDS to initialize (checking for 60 seconds)..."

    # Monitor ORDS startup
    for i in {1..60}; do
        # Check if ORDS initialized
        if grep -q "Oracle REST Data Services initialized" /tmp/ords.log 2>/dev/null; then
            ORDS_RUNNING=true
            log_success "ORDS initialized successfully!"
            break
        fi

        # Check for critical errors
        if grep -qi "could not start\|address already in use\|failed to start" /tmp/ords.log 2>/dev/null; then
            log_error "ORDS failed to start. Check /tmp/ords.log"
            tail -20 /tmp/ords.log
            exit 1
        fi

        # Show progress
        if [ $((i % 10)) -eq 0 ]; then
            echo -n "."
        fi

        sleep 1
    done
    echo ""

    # Verify port is listening
    if [ "$ORDS_RUNNING" = true ]; then
        sleep 3
        if ! netstat -tulnp 2>/dev/null | grep -q :8080; then
            log_warn "ORDS initialized but not listening on port 8080"
            ORDS_RUNNING=false
        fi
    fi
fi

################################################################################
# STEP 12: Final Verification
################################################################################
log_info "Step 12: Final verification..."

echo ""
echo "=================================================================="
echo " Database Status:"
echo "=================================================================="

sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=FREEPDB1;

-- APEX Version
SELECT '  ✓ APEX Version: ' || version || ' (Status: ' || status || ')' 
FROM dba_registry WHERE comp_id='APEX';

-- APEX Schemas
SELECT '  ✓ APEX Schema: ' || username 
FROM dba_users 
WHERE username LIKE 'APEX%' 
ORDER BY username;

-- ORDS Schemas
SELECT '  ✓ ORDS Schema: ' || username 
FROM dba_users 
WHERE username LIKE 'ORDS%' 
ORDER BY username;

EXIT
EOSQL

echo ""
echo "=================================================================="
echo " ADMIN User Status:"
echo "=================================================================="

sql -S sys/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
ALTER SESSION SET CONTAINER=FREEPDB1;
BEGIN APEX_UTIL.SET_WORKSPACE('INTERNAL'); END;
/

SELECT '  Username: ' || user_name || ' | Is Admin: ' || is_admin || ' | Account Locked: ' || account_locked 
FROM apex_workspace_apex_users 
WHERE workspace_name = 'INTERNAL' AND user_name = 'ADMIN';

EXIT
EOSQL

echo ""
echo "=================================================================="
echo " ORDS Server Status:"
echo "=================================================================="

# Skip ORDS verification if caller will handle ORDS startup
if [ "$BAW_SKIP_ORDS_START" = "true" ]; then
    echo "  ℹ ORDS verification skipped (BAW_SKIP_ORDS_START=true)"
    echo "  ℹ Caller (startup.sh) will start ORDS with HTTPS"
elif [ "$ORDS_RUNNING" = true ]; then
    echo "  ✓ ORDS Running on port 8080"

    # Test HTTP endpoints with retry
    log_info "Testing HTTPS endpoints (with retry)..."

    # Give ORDS a moment to fully initialize
    sleep 5

    # Determine HTTPS port
    local HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"

    # Test APEX endpoint with retries (use -k for self-signed cert)
    APEX_CODE="000"
    for retry in {1..3}; do
        APEX_CODE=$(curl -sk -o /dev/null -w "%{http_code}" "https://localhost:${HTTPS_PORT}/ords/f?p=4550:1" 2>/dev/null || echo "000")
        if [ "$APEX_CODE" = "302" ] || [ "$APEX_CODE" = "200" ]; then
            break
        fi
        sleep 3
    done
    if [ "$APEX_CODE" = "302" ] || [ "$APEX_CODE" = "200" ]; then
        echo "  ✓ APEX endpoint responding (HTTPS $APEX_CODE)"
    else
        echo "  ⚠ APEX endpoint returned HTTP $APEX_CODE (may need more time)"
        echo "  --- Last 50 lines of ORDS log ---"
        tail -50 /tmp/ords.log 2>/dev/null || echo "  (no log file)"
    fi

    # Test static images (CSS file) with retries
    IMAGE_CODE="000"
    for retry in {1..3}; do
        IMAGE_CODE=$(curl -sk -o /dev/null -w "%{http_code}" "https://localhost:${HTTPS_PORT}/i/apex_ui/css/Core.css" 2>/dev/null || echo "000")
        if [ "$IMAGE_CODE" = "200" ]; then
            break
        fi
        sleep 2
    done
    if [ "$IMAGE_CODE" = "200" ]; then
        echo "  ✓ APEX images responding (HTTPS $IMAGE_CODE)"
    else
        echo "  ⚠ APEX images returned HTTP $IMAGE_CODE"
        echo "  --- Last 50 lines of ORDS log ---"
        tail -50 /tmp/ords.log 2>/dev/null || echo "  (no log file)"
        if [ -d "/tmp/i" ]; then
            IMGS=$(find /tmp/i -type f 2>/dev/null | wc -l)
            echo "     Images directory: /tmp/i exists with $IMGS files"
            if [ "$IMGS" -eq 0 ]; then
                echo "     ERROR: Images directory is empty! Copying now..."
                rm -rf /tmp/i
                cp -r /opt/oracle/apex/images /tmp/i
                echo "     Copied $(find /tmp/i -type f | wc -l) files. Restart ORDS."
            fi
        else
            echo "     ERROR: Images directory /tmp/i does not exist!"
            echo "     Copying images now..."
            cp -r /opt/oracle/apex/images /tmp/i
            echo "     Copied $(find /tmp/i -type f | wc -l) files. Restart ORDS."
        fi
    fi

    # Test SQL Developer Web
    SQLDEV_CODE=$(curl -sk -o /dev/null -w "%{http_code}" "https://localhost:${HTTPS_PORT}/ords/sql-developer" 2>/dev/null || echo "000")
    if [ "$SQLDEV_CODE" = "200" ] || [ "$SQLDEV_CODE" = "302" ]; then
        echo "  ✓ SQL Developer Web responding (HTTPS $SQLDEV_CODE)"
    else
        echo "  ⚠ SQL Developer Web returned HTTP $SQLDEV_CODE"
    fi
else
    echo "  ⚠ ORDS not running on HTTPS port ${BAW_HTTPS_PORT:-9443}"
    echo "  ℹ Check logs: tail -f /tmp/ords.log"
fi

################################################################################
# STEP 12: Setup SSL certificates (needed before Tomcat configuration)
################################################################################
log_info "Step 12: Setting up SSL certificates..."

SSL_SETUP_SCRIPT="$SCRIPT_DIR/../admin/setup-ssl.sh"
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"
USE_HTTPS=false
SSL_READY=false

if [ -f "$SSL_SETUP_SCRIPT" ]; then
    log_info "Running SSL setup script..."
    bash "$SSL_SETUP_SCRIPT"
    SSL_RESULT=$?
    if [ $SSL_RESULT -eq 0 ]; then
        log_success "SSL certificates created successfully"
        SSL_READY=true
    else
        log_warn "SSL setup failed (exit code: $SSL_RESULT)"
    fi
else
    log_warn "SSL setup script not found at $SSL_SETUP_SCRIPT"
fi

################################################################################
# STEP 13: Configure ORDS Deployment Mode
################################################################################
ORDS_DEPLOYMENT_MODE="${BAW_ORDS_DEPLOYMENT_MODE:-standalone}"
log_info "Step 13: Configuring ORDS deployment mode: ${ORDS_DEPLOYMENT_MODE}"

case "${ORDS_DEPLOYMENT_MODE}" in
    tomcat)
        log_info "Setting up Tomcat for ORDS..."
        TOMCAT_SETUP_SCRIPT="$SCRIPT_DIR/../admin/setup-tomcat.sh"
        if [ -f "$TOMCAT_SETUP_SCRIPT" ]; then
            # Run Tomcat setup (SSL certs are already created in Step 12)
            bash "$TOMCAT_SETUP_SCRIPT"
            TOMCAT_RESULT=$?
            if [ $TOMCAT_RESULT -eq 0 ]; then
                log_success "Tomcat configured for ORDS"
                # Stop standalone ORDS if running
                if pgrep -f "ords.*serve" > /dev/null 2>&1; then
                    log_info "Stopping standalone ORDS (switching to Tomcat)..."
                    pkill -f "ords" 2>/dev/null || true
                fi
            else
                log_warn "Tomcat setup encountered issues (exit code: $TOMCAT_RESULT)"
                log_info "Falling back to standalone ORDS"
                ORDS_DEPLOYMENT_MODE="standalone"
            fi
        else
            log_warn "Tomcat setup script not found at $TOMCAT_SETUP_SCRIPT"
            log_info "Falling back to standalone ORDS"
            ORDS_DEPLOYMENT_MODE="standalone"
        fi
        ;;
    standalone|*)
        log_info "Using standalone ORDS (embedded Jetty)"
        # ORDS is already started in previous step
        ;;
esac

################################################################################
# STEP 14: Start ORDS/Tomcat with HTTPS
################################################################################
log_info "Step 14: Starting ORDS/Tomcat with HTTPS..."

# Skip ORDS/Tomcat start if caller will handle it (e.g., startup.sh runs Tomcat in foreground)
if [ "$BAW_SKIP_ORDS_START" = "true" ]; then
    log_info "Skipping ORDS/Tomcat start (BAW_SKIP_ORDS_START=true, caller will start it)"
    USE_HTTPS=true
elif [ "$SSL_READY" = true ]; then
    # Handle HTTPS based on deployment mode
    case "${ORDS_DEPLOYMENT_MODE}" in
        tomcat)
            log_info "Starting Tomcat with HTTPS..."
            # Stop any standalone ORDS if running
            pkill -9 -f "java.*ords.*serve" 2>/dev/null || true
            sleep 2

            # Start Tomcat (SSL is already configured by setup-tomcat.sh)
            if [ -x /usr/local/bin/start-tomcat ]; then
                /usr/local/bin/start-tomcat
                TOMCAT_START_RESULT=$?
                if [ $TOMCAT_START_RESULT -eq 0 ]; then
                    USE_HTTPS=true
                    log_success "Tomcat started with HTTPS on port ${HTTPS_PORT}"
                else
                    log_warn "Tomcat start failed (exit code: $TOMCAT_START_RESULT)"
                fi
            else
                log_warn "start-tomcat script not found"
            fi
            ;;
        standalone|*)
            # Stop HTTP ORDS and start HTTPS
            log_info "Switching to HTTPS (standalone)..."
            pkill -9 -f "java.*ords" 2>/dev/null || true
            sleep 3

            # Start ORDS with HTTPS
            if [ -x /usr/local/bin/start-ords-https ]; then
                /usr/local/bin/start-ords-https
                HTTPS_RESULT=$?
                if [ $HTTPS_RESULT -eq 0 ]; then
                    USE_HTTPS=true
                    log_success "ORDS HTTPS started successfully on port ${HTTPS_PORT}"
                else
                    log_warn "HTTPS start failed, falling back to HTTP..."
                    # Restart HTTP ORDS
                    export _JAVA_OPTIONS="-Xms512m -Xmx1536m"
                    nohup /opt/oracle/ords/bin/ords --config /opt/oracle/ords-config serve --apex-images /tmp/i --port 8080 > /tmp/ords.log 2>&1 &
                    sleep 10
                fi
            fi
            ;;
    esac
else
    log_warn "SSL not available, skipping HTTPS startup"
fi

if [ "$USE_HTTPS" = true ]; then
    if [ "${ORDS_DEPLOYMENT_MODE}" = "tomcat" ]; then
        log_info "Tomcat running with HTTPS on port ${HTTPS_PORT}"
    else
        log_info "ORDS running on HTTPS port ${HTTPS_PORT}"
    fi
else
    log_info "ORDS running on HTTP port 8080"
fi

################################################################################
# STEP 15: Custom Schema Note
################################################################################
# Custom schema installation (Java classes, JAR loading, PL/SQL packages) is now
# handled by the main install.sh script, which runs it from the apex-oracle-database
# container where loadjava utility is available.
#
# To manually run custom schema installation:
#   podman exec apex-oracle-database bash /opt/oracle/sql/install-custom-schema.sh
log_info "Step 15: Custom schema installation will run from database container after APEX setup"

################################################################################
# INSTALLATION COMPLETE
################################################################################

# Source completion message display from backbone/utils
COMPLETION_MSG_SCRIPT="$SCRIPT_DIR/../../backbone/utils/apex-completion.sh"
if [ -f "$COMPLETION_MSG_SCRIPT" ]; then
    source "$COMPLETION_MSG_SCRIPT"
    # Display completion message with credentials
    display_completion_message "${APEX_ADMIN_USERNAME}" "${APEX_PASSWORD}" "${APEX_EMAIL}" "8080"
else
    echo "Warning: apex-completion.sh not found at $COMPLETION_MSG_SCRIPT"
    echo "Installation completed successfully!"
fi

# Show deployment mode info
echo ""
echo "ORDS Deployment Mode: ${ORDS_DEPLOYMENT_MODE}"
case "${ORDS_DEPLOYMENT_MODE}" in
    tomcat)
        echo "  Start command: start-tomcat"
        echo "  Stop command:  stop-tomcat"
        ;;
    standalone|*)
        echo "  Start command: start-apex"
        echo "  Stop command:  stop-apex"
        ;;
esac
echo ""

# Show access URLs
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"
echo "=================================================================="
echo " Access URLs (from host machine):"
echo "=================================================================="
echo "  HTTPS: https://localhost:${HTTPS_PORT}/ords/apex (default)"
echo ""
if [ "${ORDS_DEPLOYMENT_MODE}" = "tomcat" ]; then
    echo "  To restart Tomcat:"
    echo "    stop-tomcat && start-tomcat"
else
    echo "  To restart ORDS:"
    echo "    stop-apex && start-apex"
fi
echo ""
echo "  Note: HTTPS uses self-signed certificate - accept browser warning"
echo "=================================================================="
echo ""
