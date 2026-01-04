#!/bin/bash
################################################################################
# Oracle ORDS Installation Script
# This script runs FROM INSIDE the apex-oracle-server container
# Installs and configures ORDS to connect to APEX in the database container
################################################################################

trap 'echo "ERROR: Script failed at line $LINENO with exit code $?" >&2' ERR

set -e

export TERM="${TERM:-xterm}"

################################################################################
# LOGGING SETUP
################################################################################
INSTALL_LOG="/tmp/ords_install.log"
exec > >(tee -a "${INSTALL_LOG}") 2>&1
echo ""
echo "================================================================================"
echo " ORDS Installation Log Started: $(date '+%Y-%m-%d %H:%M:%S')"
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
# XML Escape function for passwords with special characters
# This prevents XML parsing errors in ORDS configuration files
################################################################################
xml_escape() {
    local input="$1"
    # Order matters! & must be escaped first
    input="${input//&/&amp;}"
    input="${input//</&lt;}"
    input="${input//>/&gt;}"
    input="${input//\"/&quot;}"
    input="${input//\'/&apos;}"
    echo "$input"
}

################################################################################
# Configuration from environment variables
################################################################################
DB_HOST="${BAW_DB_HOST:-oracle-db}"
DB_PORT="${BAW_DB_PORT:-1521}"
DB_SERVICE="${BAW_DB_SERVICE:-FREEPDB1}"
SYS_PASSWORD="${BAW_DB_PASSWORD}"
APEX_PASSWORD="${BAW_APEX_ADMIN_PASSWORD:-${BAW_DB_PASSWORD}}"

# Escape passwords for XML/ORDS configuration
SYS_PASSWORD_ESCAPED=$(xml_escape "$SYS_PASSWORD")
APEX_PASSWORD_ESCAPED=$(xml_escape "$APEX_PASSWORD")
ORDS_DEPLOYMENT_MODE="${BAW_ORDS_DEPLOYMENT_MODE:-standalone}"

# Validate critical settings
if [ -z "$SYS_PASSWORD" ]; then
    log_error "BAW_DB_PASSWORD is not set!"
    exit 1
fi

log_info "Starting ORDS installation in server container..."
log_info "Database: ${DB_HOST}:${DB_PORT}/${DB_SERVICE}"
log_info "Deployment mode: ${ORDS_DEPLOYMENT_MODE}"

################################################################################
# STEP 1: Verify ORDS is present
################################################################################
log_info "Step 1: Verifying ORDS installation files..."

if [ ! -d "/opt/oracle/ords" ]; then
    log_error "ORDS directory not found at /opt/oracle/ords"
    exit 1
fi

ORDS_SIZE=$(du -sh /opt/oracle/ords | cut -f1)
log_success "ORDS found (${ORDS_SIZE})"

################################################################################
# STEP 2: Check Database Connection
################################################################################
log_info "Step 2: Testing database connection..."

# Wait for database to be ready
MAX_WAIT=${BAW_STARTUP_DB_WAIT_TIMEOUT:-120}
WAIT_INTERVAL=${BAW_STARTUP_DB_WAIT_INTERVAL:-5}
WAITED=0

while [ $WAITED -lt $MAX_WAIT ]; do
    if sql system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} << EOF > /dev/null 2>&1
SELECT 1 FROM DUAL;
EXIT
EOF
    then
        log_success "Database connection successful"
        break
    fi
    echo -n "."
    sleep $WAIT_INTERVAL
    WAITED=$((WAITED + WAIT_INTERVAL))
done

if [ $WAITED -ge $MAX_WAIT ]; then
    log_error "Cannot connect to database at ${DB_HOST}:${DB_PORT}/${DB_SERVICE}"
    exit 1
fi

################################################################################
# STEP 3: Verify APEX is installed in database
################################################################################
log_info "Step 3: Verifying APEX installation in database..."

APEX_INSTALLED=$(sql -S system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} <<EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
SELECT COUNT(*) FROM dba_registry WHERE comp_id='APEX';
EXIT
EOF
)

if [ "${APEX_INSTALLED}" = "0" ] || [ -z "${APEX_INSTALLED}" ]; then
    log_error "APEX is not installed in the database!"
    log_error "Please run APEX installation in the database container first."
    exit 1
fi

sql -S system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} << 'EOSQL'
SET HEADING OFF FEEDBACK OFF
SELECT 'APEX Version: ' || comp_name || ' ' || version || ' (' || status || ')'
FROM dba_registry WHERE comp_id='APEX';
EXIT
EOSQL

log_success "APEX is installed in database"

################################################################################
# STEP 4: Copy APEX Images
################################################################################
log_info "Step 4: Copying APEX images..."

# APEX images should be in the shared volume from database container
# or we can copy from a local APEX installation if available
APEX_IMAGES_SRC="/opt/oracle/apex/images"
APEX_IMAGES_DEST="/tmp/i"

if [ -d "$APEX_IMAGES_SRC" ]; then
    rm -rf $APEX_IMAGES_DEST
    cp -r $APEX_IMAGES_SRC $APEX_IMAGES_DEST
    IMAGES_COUNT=$(find $APEX_IMAGES_DEST -type f | wc -l)
    log_success "APEX images copied: ${IMAGES_COUNT} files"
else
    log_warn "APEX images not found at $APEX_IMAGES_SRC"
    log_warn "Images will need to be copied manually"
fi

################################################################################
# STEP 5: Install ORDS
################################################################################
log_info "Step 5: Installing ORDS..."

ORDS_CONFIG="/opt/oracle/ords-config"

# Create config directory
mkdir -p ${ORDS_CONFIG}/databases/default
mkdir -p ${ORDS_CONFIG}/global

# Check if ORDS is already installed in database
ORDS_INSTALLED=$(sql -S system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} <<EOF 2>/dev/null | grep -oE '^[[:space:]]*[0-9]+[[:space:]]*$' | tr -d '[:space:]'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
SELECT COUNT(*) FROM dba_users WHERE username = 'ORDS_PUBLIC_USER';
EXIT
EOF
)

if [ "${ORDS_INSTALLED}" != "0" ] && [ -n "${ORDS_INSTALLED}" ] && [ -f "${ORDS_CONFIG}/databases/default/pool.xml" ]; then
    log_warn "ORDS already installed, skipping installation..."
else
    log_info "Running ORDS installation..."
    cd ${ORDS_CONFIG}

    /opt/oracle/ords/bin/ords --config ${ORDS_CONFIG} install \
        --admin-user SYS \
        --db-hostname ${DB_HOST} \
        --db-port ${DB_PORT} \
        --db-servicename ${DB_SERVICE} \
        --proxy-user \
        --feature-db-api true \
        --feature-rest-enabled-sql true \
        --feature-sdw true << EOINPUT 2>&1 | tee /tmp/ords_install_output.log
${SYS_PASSWORD}
${APEX_PASSWORD}
${APEX_PASSWORD}
EOINPUT

    if grep -qi "error\|failed" /tmp/ords_install_output.log && ! grep -q "completed" /tmp/ords_install_output.log; then
        log_error "ORDS installation failed"
        tail -20 /tmp/ords_install_output.log
        exit 1
    fi

    log_success "ORDS installed successfully"

    # Fix XML special characters in pool.xml password
    # ORDS doesn't escape special chars when writing the config
    POOL_XML="${ORDS_CONFIG}/databases/default/pool.xml"
    if [ -f "$POOL_XML" ]; then
        log_info "Fixing XML special characters in pool.xml..."
        # Create a backup
        cp "$POOL_XML" "${POOL_XML}.bak"

        # Read the password from the file and escape it
        CURRENT_PASSWORD=$(grep 'key="db.password"' "$POOL_XML" | sed 's/.*>\(.*\)<.*/\1/')
        if [ -n "$CURRENT_PASSWORD" ]; then
            # Escape XML special characters (order matters - & first!)
            ESCAPED_PASSWORD=$(echo "$CURRENT_PASSWORD" | \
                sed 's/&/\&amp;/g' | \
                sed 's/</\&lt;/g' | \
                sed 's/>/\&gt;/g' | \
                sed 's/"/\&quot;/g' | \
                sed "s/'/\&apos;/g")

            # Only update if escaping changed something
            if [ "$CURRENT_PASSWORD" != "$ESCAPED_PASSWORD" ]; then
                log_info "Escaping special characters in password..."
                sed -i "s|<entry key=\"db.password\">.*</entry>|<entry key=\"db.password\">${ESCAPED_PASSWORD}</entry>|" "$POOL_XML"
                log_success "pool.xml password escaped successfully"
            fi
        fi
    fi
fi

################################################################################
# STEP 6: Configure ORDS
################################################################################
log_info "Step 6: Configuring ORDS..."

# Unlock ORDS accounts
sql system/${SYS_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} << 'EOSQL' > /dev/null 2>&1
ALTER USER ORDS_PUBLIC_USER ACCOUNT UNLOCK;
ALTER USER ORDS_METADATA ACCOUNT UNLOCK;
EXIT
EOSQL

# CRITICAL: Set plsql.gateway.mode to proxied - required for APEX login to work!
# Without this, you get 404 errors after login
log_info "Setting plsql.gateway.mode to proxied (required for APEX)..."
/opt/oracle/ords/bin/ords --config ${ORDS_CONFIG} config set plsql.gateway.mode proxied

# Create/update global settings with landing page redirect
cat > ${ORDS_CONFIG}/global/settings.xml << SETTINGSEOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">
<properties>
<comment>Global ORDS Settings</comment>
<entry key="database.api.enabled">true</entry>
<entry key="feature.sdw">true</entry>
<entry key="restEnabledSql.active">true</entry>
<entry key="jdbc.statementTimeout">900</entry>
<entry key="standalone.doc.root">/tmp/i</entry>
<entry key="standalone.static.context.path">/i</entry>
<entry key="misc.defaultPage">/apex</entry>
</properties>
SETTINGSEOF

log_success "ORDS configured"

################################################################################
# STEP 7: Create Management Scripts
################################################################################
log_info "Step 7: Creating ORDS management scripts..."

# Create start-ords script
cat > /usr/local/bin/start-ords << 'EOFSCRIPT'
#!/bin/bash
ORDS_BIN="/opt/oracle/ords/bin/ords"
ORDS_CONFIG="/opt/oracle/ords-config"
APEX_IMAGES="/tmp/i"
ORDS_LOG="/tmp/ords.log"
ORDS_PORT="8080"

echo "Starting ORDS..."

# Kill existing ORDS
pkill -9 -f "java.*ords" 2>/dev/null || true
sleep 2

# Verify config exists
if [ ! -f "${ORDS_CONFIG}/databases/default/pool.xml" ]; then
    echo "ERROR: ORDS configuration not found"
    exit 1
fi

# Start ORDS
export _JAVA_OPTIONS="-Xms512m -Xmx1536m"
nohup ${ORDS_BIN} --config "${ORDS_CONFIG}" serve \
  --apex-images "${APEX_IMAGES}" \
  --port ${ORDS_PORT} > "${ORDS_LOG}" 2>&1 &

echo "ORDS started with PID: $!"
echo "Waiting for initialization..."

for i in {1..60}; do
    if grep -q "Oracle REST Data Services initialized" "${ORDS_LOG}" 2>/dev/null; then
        echo "✓ ORDS started successfully on port ${ORDS_PORT}"
        exit 0
    fi
    sleep 1
done

echo "⚠ Timeout - check logs: ${ORDS_LOG}"
exit 1
EOFSCRIPT

chmod +x /usr/local/bin/start-ords

# Create stop-ords script
cat > /usr/local/bin/stop-ords << 'EOFSCRIPT'
#!/bin/bash
echo "Stopping ORDS..."
pkill -9 -f "java.*ords" 2>/dev/null || true
sleep 2
echo "ORDS stopped"
EOFSCRIPT

chmod +x /usr/local/bin/stop-ords

log_success "Management scripts created"

################################################################################
# STEP 8: Setup SSL and Deployment Mode (HTTPS only)
################################################################################
log_info "Step 8: Setting up SSL and deployment mode (HTTPS only)..."

# Kill any existing ORDS
pkill -9 -f "ords" 2>/dev/null || true
sleep 3

SCRIPT_DIR="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
SSL_SETUP_SCRIPT="$SCRIPT_DIR/../admin/setup-ssl.sh"
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"
USE_HTTPS=false

# Setup SSL if script exists
if [ -f "$SSL_SETUP_SCRIPT" ]; then
    log_info "Running SSL setup..."
    bash "$SSL_SETUP_SCRIPT"
    if [ $? -eq 0 ]; then
        log_success "SSL certificates created"

        # Check if we should skip starting ORDS/Tomcat
        # (startup.sh will start it in foreground mode instead)
        if [ "$BAW_SKIP_ORDS_START" = "true" ]; then
            log_info "Skipping ORDS/Tomcat start (will be started by container startup)"
            USE_HTTPS=true
        else
            # Handle deployment mode
            case "${ORDS_DEPLOYMENT_MODE}" in
                tomcat)
                    log_info "Configuring Tomcat..."
                    TOMCAT_SETUP_SCRIPT="$SCRIPT_DIR/../admin/setup-tomcat.sh"
                    if [ -f "$TOMCAT_SETUP_SCRIPT" ]; then
                        # Kill ALL Java/ORDS processes to free up ports 8080 and 9443
                        log_info "Stopping any running ORDS/Java processes..."
                        pkill -9 -f "ords.*serve" 2>/dev/null || true
                        pkill -9 -f "java.*ords" 2>/dev/null || true
                        pkill -9 -f "org.apache.catalina" 2>/dev/null || true
                        sleep 5

                        bash "$TOMCAT_SETUP_SCRIPT"
                        if [ $? -eq 0 ]; then
                            /usr/local/bin/start-tomcat
                            USE_HTTPS=true
                        fi
                    fi
                    ;;
                standalone|*)
                    log_info "Starting ORDS..."
                    pkill -9 -f "java.*ords" 2>/dev/null || true
                    sleep 3
                    if [ -x /usr/local/bin/start-ords ]; then
                        /usr/local/bin/start-ords
                        USE_HTTPS=true
                    fi
                    ;;
            esac
        fi
    fi
else
    log_warn "SSL setup script not found"
fi

################################################################################
# STEP 9: Final Verification
################################################################################
log_info "Step 9: Final verification..."

echo ""
echo "=================================================================="
echo " ORDS Status:"
echo "=================================================================="

# Wait for ORDS/Tomcat to start
sleep 5

if [ "$USE_HTTPS" = true ]; then
    # Check HTTPS endpoint
    APEX_CODE=$(curl -sk -o /dev/null -w "%{http_code}" https://localhost:${HTTPS_PORT}/ords/apex 2>/dev/null || echo "000")
    if [ "$APEX_CODE" = "302" ] || [ "$APEX_CODE" = "200" ]; then
        echo "  ✓ ORDS running on HTTPS port ${HTTPS_PORT}"
        echo "  ✓ APEX endpoint responding (HTTP $APEX_CODE)"
    else
        echo "  ⚠ APEX endpoint returned HTTP $APEX_CODE"
        echo "  Check logs: tail -f /tmp/ords-https.log"
    fi

    IMAGE_CODE=$(curl -sk -o /dev/null -w "%{http_code}" https://localhost:${HTTPS_PORT}/i/apex_ui/css/Core.css 2>/dev/null || echo "000")
    if [ "$IMAGE_CODE" = "200" ]; then
        echo "  ✓ APEX images responding"
    else
        echo "  ⚠ APEX images returned HTTP $IMAGE_CODE"
    fi
else
    echo "  ⚠ HTTPS not configured - SSL setup may have failed"
    echo "  Check logs: tail -f /tmp/ords.log"
fi

################################################################################
# INSTALLATION COMPLETE
################################################################################
echo ""
echo "================================================================================"
echo " ORDS Installation Complete!"
echo "================================================================================"
echo ""
echo " Deployment Mode: ${ORDS_DEPLOYMENT_MODE}"
echo " Access URL: https://localhost:${HTTPS_PORT}/ords/apex"
echo ""
echo " Management Commands:"
if [ "$ORDS_DEPLOYMENT_MODE" = "tomcat" ]; then
    echo "   start-tomcat   - Start Tomcat"
    echo "   stop-tomcat    - Stop Tomcat"
    echo "   restart-tomcat - Restart Tomcat"
else
    echo "   start-ords     - Start ORDS"
    echo "   stop-ords      - Stop ORDS"
fi
echo ""
echo " Note: Uses self-signed certificate - accept browser warning"
echo "================================================================================"
echo ""

log_success "ORDS installation complete!"
