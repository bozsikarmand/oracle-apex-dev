#!/bin/bash
################################################################################
# Load JAR files into Oracle Database using loadjava
#
# This script runs INSIDE the database container where loadjava is available.
# It downloads and loads JAR dependencies required by custom Java classes.
#
# Usage: podman exec apex-oracle-database /opt/oracle/sql/load-jars-from-db.sh
################################################################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

################################################################################
# Configuration
################################################################################
# Read from environment or secrets
load_secret() {
    local secret_name="$1"
    local secret_file="/run/secrets/${secret_name}"
    if [ -f "$secret_file" ]; then
        cat "$secret_file"
    fi
}

# Configuration from environment/secrets
DB_HOST="${BAW_DB_HOST:-localhost}"
DB_PORT="${BAW_DB_PORT:-1521}"
DB_SERVICE="${BAW_DB_SERVICE:-FREEPDB1}"
WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-CENTRAL}"
WORKSPACE_PASSWORD="${BAW_WORKSPACE_PASSWORD:-$(load_secret 'apex-dev_workspace_password')}"

# Find loadjava
LOADJAVA_CMD=""
if [ -f "$ORACLE_HOME/bin/loadjava" ]; then
    LOADJAVA_CMD="$ORACLE_HOME/bin/loadjava"
elif [ -f "/opt/oracle/product/26ai/dbhomeFree/bin/loadjava" ]; then
    LOADJAVA_CMD="/opt/oracle/product/26ai/dbhomeFree/bin/loadjava"
elif [ -f "/opt/oracle/product/23ai/dbhomeFree/bin/loadjava" ]; then
    LOADJAVA_CMD="/opt/oracle/product/23ai/dbhomeFree/bin/loadjava"
else
    LOADJAVA_CMD=$(find /opt/oracle -name loadjava 2>/dev/null | head -1)
fi

if [ -z "$LOADJAVA_CMD" ] || [ ! -f "$LOADJAVA_CMD" ]; then
    log_error "loadjava not found in ORACLE_HOME"
    exit 1
fi

log_info "Using loadjava: $LOADJAVA_CMD"

# JAR download directory
JAR_DIR="/tmp/oracle_jars"
mkdir -p "$JAR_DIR"

################################################################################
# JAR Files to load (in dependency order)
################################################################################
JAR_FILES=(
    # Bouncy Castle (Cryptography) - version 1.83
    "https://repo1.maven.org/maven2/org/bouncycastle/bcprov-jdk15to18/1.83/bcprov-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcutil-jdk15to18/1.83/bcutil-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpkix-jdk15to18/1.83/bcpkix-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcmail-jdk15to18/1.83/bcmail-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpg-jdk15to18/1.83/bcpg-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bctls-jdk15to18/1.83/bctls-jdk15to18-1.83.jar"
    # Cryptacular (Passay dependency)
    "https://repo1.maven.org/maven2/org/cryptacular/cryptacular/1.2.7/cryptacular-1.2.7.jar"
    # Passay (Password Policy)
    "https://repo1.maven.org/maven2/org/passay/passay/1.6.6/passay-1.6.6.jar"
    # Maxmind (GeoIP)
    "https://repo1.maven.org/maven2/com/maxmind/db/maxmind-db/2.1.0/maxmind-db-2.1.0.jar"
    # Univocity (browscap dependency)
    "https://repo1.maven.org/maven2/com/sonofab1rd/univocity-parsers/2.10.2/univocity-parsers-2.10.2.jar"
    # browscap-java
    "https://repo1.maven.org/maven2/com/blueconic/browscap-java/1.5.1/browscap-java-1.5.1.jar"
    # SLF4J
    "https://repo1.maven.org/maven2/org/slf4j/slf4j-api/1.7.36/slf4j-api-1.7.36.jar"
    "https://repo1.maven.org/maven2/org/slf4j/slf4j-nop/1.7.36/slf4j-nop-1.7.36.jar"
    # Password4j
    "https://repo1.maven.org/maven2/com/password4j/password4j/1.8.2/password4j-1.8.2.jar"
)

################################################################################
# Download JAR files
################################################################################
download_jars() {
    log_info "Downloading JAR dependencies..."

    local count=0
    local failed=0

    for jar_url in "${JAR_FILES[@]}"; do
        local jar_name=$(basename "$jar_url")
        local jar_path="${JAR_DIR}/${jar_name}"

        if [ -f "$jar_path" ]; then
            log_info "Already exists: $jar_name"
            ((count++))
            continue
        fi

        log_info "Downloading: $jar_name"
        if curl -fsSL -o "$jar_path" "$jar_url" 2>/dev/null; then
            log_success "Downloaded: $jar_name"
            ((count++))
        else
            log_error "Failed: $jar_name"
            ((failed++))
        fi
    done

    log_success "Downloaded $count JAR files ($failed failed)"
}

################################################################################
# Load JAR files using loadjava
################################################################################
load_jars() {
    log_info "Loading JAR files into ${WORKSPACE_SCHEMA} schema..."

    if [ -z "$WORKSPACE_PASSWORD" ]; then
        log_error "WORKSPACE_PASSWORD not set"
        exit 1
    fi

    local connect_string="${WORKSPACE_SCHEMA}/${WORKSPACE_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}"

    local count=0
    local failed=0

    for jar_url in "${JAR_FILES[@]}"; do
        local jar_name=$(basename "$jar_url")
        local jar_path="${JAR_DIR}/${jar_name}"

        if [ ! -f "$jar_path" ]; then
            log_warn "JAR not found: $jar_name"
            continue
        fi

        log_info "Loading: $jar_name"

        # loadjava options:
        # -v = verbose
        # -thin = use thin JDBC driver
        # -user = connection string
        # NO -r (resolve) - let COMPILE_SCHEMA handle it
        if "$LOADJAVA_CMD" -v -thin -user "$connect_string" "$jar_path" 2>&1; then
            log_success "Loaded: $jar_name"
            ((count++))
        else
            log_warn "Failed: $jar_name (may need multiple passes)"
            ((failed++))
        fi
    done

    log_info "Loaded $count JAR files, $failed failed"

    # Recompile schema to resolve dependencies
    if [ $count -gt 0 ]; then
        log_info "Recompiling schema objects..."
        sqlplus -s /nolog << EOF
CONNECT ${WORKSPACE_SCHEMA}/${WORKSPACE_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}
SET SERVEROUTPUT ON
BEGIN
    DBMS_OUTPUT.PUT_LINE('Compiling schema ' || USER);
    DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE);
    DBMS_OUTPUT.PUT_LINE('Compilation complete');
END;
/
EXIT;
EOF
    fi
}

################################################################################
# Check Java objects status
################################################################################
check_status() {
    log_info "Checking Java objects status..."

    sqlplus -s /nolog << EOF
CONNECT ${WORKSPACE_SCHEMA}/${WORKSPACE_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}
SET PAGESIZE 100
SET LINESIZE 200

PROMPT
PROMPT === Java Objects Summary ===
SELECT object_type, status, COUNT(*) as cnt
FROM user_objects
WHERE object_type LIKE '%JAVA%'
GROUP BY object_type, status
ORDER BY object_type, status;

PROMPT
PROMPT === Invalid Java Objects (if any) ===
SELECT object_name, object_type, status
FROM user_objects
WHERE object_type LIKE '%JAVA%'
AND status = 'INVALID'
AND ROWNUM <= 20;

EXIT;
EOF
}

################################################################################
# Main
################################################################################
echo ""
echo "========================================"
echo " Load JAR Dependencies into Oracle"
echo "========================================"
echo ""
echo "Configuration:"
echo "  Schema: $WORKSPACE_SCHEMA"
echo "  Host: $DB_HOST:$DB_PORT"
echo "  Service: $DB_SERVICE"
echo "  loadjava: $LOADJAVA_CMD"
echo ""

download_jars
load_jars
check_status

log_success "JAR loading complete!"
