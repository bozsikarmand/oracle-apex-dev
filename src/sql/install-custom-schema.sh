#!/bin/bash
################################################################################
# Custom Schema Installation Script
# Installs Java classes, migration scripts, PL/SQL packages, and tables
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Configuration from environment
# Supports both BAW_ (container runtime) and ENV_ (.env file) prefixes
DB_HOST="${BAW_DB_HOST:-${ENV_IP_DB_SERVER:-oracle-db}}"
DB_PORT="${BAW_DB_PORT:-${ENV_DB_PORT_LISTENER:-1521}}"
DB_SERVICE="${BAW_DB_SERVICE:-${ENV_DB_SERVICE:-FREEPDB1}}"
DB_ADMIN_USER="${BAW_DB_ADMIN_USER:-${ENV_DB_ADMIN_USER:-system}}"
DB_PASSWORD="${BAW_DB_PASSWORD:-${ENV_DB_PASSWORD:-}}"

# Custom schema settings (BAW_ from container, ENV_ from .env file)
BAW_LIB_PASSWORD="${BAW_LIB_PASSWORD:-${ENV_BAW_LIB_PASSWORD:-${DB_PASSWORD}}}"
BAW_LIB_LOG_PASSWORD="${BAW_LIB_LOG_PASSWORD:-${ENV_BAW_LIB_LOG_PASSWORD:-${DB_PASSWORD}}}"
BAW_WORKSPACE_SCHEMA="${BAW_WORKSPACE_SCHEMA:-${ENV_BAW_WORKSPACE_SCHEMA:-DEV_WORKSPACE}}"
BAW_WORKSPACE_PASSWORD="${BAW_WORKSPACE_PASSWORD:-${ENV_BAW_WORKSPACE_PASSWORD:-${DB_PASSWORD}}}"
BAW_CONTAINER_NAME="${BAW_CONTAINER_NAME:-${ENV_BAW_CONTAINER_NAME:-${DB_SERVICE}}}"

# Schema hierarchy:
# - LIB: Contains base tables (lib_users, lib_applications, etc.)
# - LIB_LOG: Contains audit/log tables (lib_users_log, etc.)
# - WORKSPACE (DEV_WORKSPACE): Contains Java classes, PL/SQL packages, views, synonyms

# SQL directories - supports both apex-oracle-server (/usr/baw/sql) and apex-oracle-database (/opt/oracle/sql)
if [ -d "/opt/oracle/sql" ]; then
    SCRIPT_DIR="/opt/oracle/sql"
fi
JAVA_DIR="${SCRIPT_DIR}/java"
MIGRATION_DIR="${SCRIPT_DIR}/migration"
PKGS_DIR="${SCRIPT_DIR}/pkgs"

# JAR download directory
JAR_DIR="/tmp/oracle_jars"

# Java JAR dependencies required for custom Java classes
JAR_FILES=(
    # --- Bouncy Castle (Cryptography) ---
    "https://repo1.maven.org/maven2/org/bouncycastle/bcprov-jdk15to18/1.82/bcprov-jdk15to18-1.82.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcutil-jdk15to18/1.82/bcutil-jdk15to18-1.82.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpkix-jdk15to18/1.82/bcpkix-jdk15to18-1.82.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcmail-jdk15to18/1.82/bcmail-jdk15to18-1.82.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpg-jdk15to18/1.82/bcpg-jdk15to18-1.82.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bctls-jdk15to18/1.82/bctls-jdk15to18-1.82.jar"

    # --- Cryptacular (Passay dependency) ---
    "https://repo1.maven.org/maven2/org/cryptacular/cryptacular/1.2.7/cryptacular-1.2.7.jar"

    # --- Passay (Password Policy) ---
    "https://repo1.maven.org/maven2/org/passay/passay/1.6.6/passay-1.6.6.jar"

    # --- Maxmind (GeoIP) ---
    "https://repo1.maven.org/maven2/com/maxmind/db/maxmind-db/2.1.0/maxmind-db-2.1.0.jar"

    # --- Univocity ---
    "https://repo1.maven.org/maven2/com/sonofab1rd/univocity-parsers/2.10.2/univocity-parsers-2.10.2.jar"

    # --- browscap-java ---
    "https://repo1.maven.org/maven2/com/blueconic/browscap-java/1.5.1/browscap-java-1.5.1.jar"

    # --- SLF4J-API (Logging API) ---
    "https://repo1.maven.org/maven2/org/slf4j/slf4j-api/1.7.36/slf4j-api-1.7.36.jar"

    # --- SLF4J-NOP (Logging Implementation) ---
    "https://repo1.maven.org/maven2/org/slf4j/slf4j-nop/1.7.36/slf4j-nop-1.7.36.jar"

    # --- Password4j (Password Hashing) ---
    "https://repo1.maven.org/maven2/com/password4j/password4j/1.8.2/password4j-1.8.2.jar"
)

echo ""
echo "=============================================="
echo " Custom Schema Installation"
echo "=============================================="
echo ""

################################################################################
# Check prerequisites
################################################################################
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check for SQLcl or SQL*Plus
    if command -v sql &> /dev/null; then
        SQL_CMD="sql"
        log_info "Using SQLcl"
    elif command -v sqlplus &> /dev/null; then
        SQL_CMD="sqlplus"
        log_info "Using SQL*Plus"
    else
        log_error "Neither SQLcl nor SQL*Plus found"
        return 1
    fi

    # Check for password
    if [ -z "$DB_PASSWORD" ]; then
        log_error "DB_PASSWORD not set"
        return 1
    fi

    # Check directories exist
    for dir in "$JAVA_DIR" "$MIGRATION_DIR" "$PKGS_DIR" "$TABLES_DIR"; do
        if [ ! -d "$dir" ]; then
            log_warn "Directory not found: $dir"
        fi
    done

    log_success "Prerequisites check passed"
    return 0
}

################################################################################
# Execute SQL file (with wrapper for clean exit)
# Usage: execute_sql_file <sql_file> <description> [schema_user] [schema_password]
################################################################################
execute_sql_file() {
    local sql_file="$1"
    local description="$2"
    local schema_user="${3:-$DB_ADMIN_USER}"
    local schema_password="${4:-$DB_PASSWORD}"

    if [ ! -f "$sql_file" ]; then
        log_warn "SQL file not found: $sql_file"
        return 1
    fi

    log_info "Executing: $description (as $schema_user)"

    # Create wrapper that disables prompting and ensures clean exit
    cat > /tmp/sql_wrapper.sql << EOF
SET DEFINE OFF
SET FEEDBACK ON
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE

@${sql_file}

COMMIT;
EXIT;
EOF

    if [ "$SQL_CMD" = "sql" ]; then
        sql -s "${schema_user}/${schema_password}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/sql_wrapper.sql > /tmp/sql_output.log 2>&1
    else
        sqlplus -s "${schema_user}/${schema_password}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/sql_wrapper.sql > /tmp/sql_output.log 2>&1
    fi

    local result=$?

    if [ $result -ne 0 ]; then
        log_error "Failed: $description"
        cat /tmp/sql_output.log
        return 1
    fi

    # Check for ORA- errors in output
    if grep -q "ORA-" /tmp/sql_output.log; then
        log_warn "SQL warnings in: $description"
        grep "ORA-" /tmp/sql_output.log
    fi

    return 0
}

################################################################################
# Execute SQL file with substitution variables (for migrations)
################################################################################
execute_sql_with_vars() {
    local sql_file="$1"
    local description="$2"

    if [ ! -f "$sql_file" ]; then
        log_warn "SQL file not found: $sql_file"
        return 1
    fi

    log_info "Executing: $description"

    # Substitution variable values (already set from ENV_ variables at top of script)
    local lib_password="${BAW_LIB_PASSWORD}"
    local lib_log_password="${BAW_LIB_LOG_PASSWORD}"
    local workspace_schema="${BAW_WORKSPACE_SCHEMA}"
    local container_name="${BAW_CONTAINER_NAME}"

    # Create wrapper with variable definitions
    cat > /tmp/sql_wrapper.sql << EOF
-- Define substitution variables for migration scripts
DEFINE lib_password = '${lib_password}'
DEFINE lib_log_password = '${lib_log_password}'
DEFINE workspace_schema = '${workspace_schema}'
DEFINE container_name = '${container_name}'

SET FEEDBACK ON
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE

@${sql_file}

COMMIT;
EXIT;
EOF

    log_info "  Connecting as: ${DB_ADMIN_USER}"

    if [ "$SQL_CMD" = "sql" ]; then
        sql -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/sql_wrapper.sql > /tmp/sql_output.log 2>&1
    else
        sqlplus -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/sql_wrapper.sql > /tmp/sql_output.log 2>&1
    fi

    local result=$?

    if [ $result -ne 0 ]; then
        log_error "Failed: $description"
        cat /tmp/sql_output.log
        return 1
    fi

    # Check for ORA- errors in output
    if grep -q "ORA-" /tmp/sql_output.log; then
        log_warn "SQL warnings in: $description"
        grep "ORA-" /tmp/sql_output.log
    fi

    return 0
}

################################################################################
# Download JAR dependencies
################################################################################
download_jar_dependencies() {
    log_info "Downloading JAR dependencies..."

    mkdir -p "$JAR_DIR"

    local jar_count=0
    local failed_count=0

    for jar_url in "${JAR_FILES[@]}"; do
        local jar_name=$(basename "$jar_url")
        local jar_path="${JAR_DIR}/${jar_name}"

        # Skip if already downloaded
        if [ -f "$jar_path" ]; then
            log_info "Already exists: $jar_name"
            ((jar_count++))
            continue
        fi

        log_info "Downloading: $jar_name"
        if curl -fL --connect-timeout 30 --max-time 120 -o "$jar_path" "$jar_url" 2>/tmp/curl_error.log; then
            log_success "Downloaded: $jar_name ($(du -h "$jar_path" | cut -f1))"
            ((jar_count++))
        else
            local curl_exit=$?
            log_error "Failed to download: $jar_name (curl exit code: $curl_exit)"
            log_error "URL: $jar_url"
            if [ -f /tmp/curl_error.log ]; then
                cat /tmp/curl_error.log
            fi
            ((failed_count++))
        fi
    done

    log_success "Downloaded $jar_count JAR files ($failed_count failed)"

    # List downloaded files
    if [ -d "$JAR_DIR" ]; then
        log_info "JAR files in $JAR_DIR:"
        ls -lh "$JAR_DIR"/*.jar 2>/dev/null || log_warn "No JAR files found"
    fi
}

################################################################################
# Load JAR files into Oracle database using loadjava utility
# JAR files are loaded into the WORKSPACE schema (where Java classes will be)
################################################################################
load_jar_dependencies() {
    log_info "Loading JAR dependencies into ${BAW_WORKSPACE_SCHEMA} schema..."

    if [ ! -d "$JAR_DIR" ] || [ -z "$(ls -A $JAR_DIR/*.jar 2>/dev/null)" ]; then
        log_warn "No JAR files found in $JAR_DIR"
        return 0
    fi

    local jar_count=0
    local failed_count=0
    # Load into workspace schema where Java classes will be created
    local connect_string="${BAW_WORKSPACE_SCHEMA}/${BAW_WORKSPACE_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}"

    # Check if loadjava is available (Oracle DB container paths)
    local loadjava_cmd=""
    if command -v loadjava &> /dev/null; then
        loadjava_cmd="loadjava"
    elif [ -f "$ORACLE_HOME/bin/loadjava" ]; then
        loadjava_cmd="$ORACLE_HOME/bin/loadjava"
    elif [ -f "/opt/oracle/product/23ai/dbhomeFree/bin/loadjava" ]; then
        # Oracle Free 23ai container path
        loadjava_cmd="/opt/oracle/product/23ai/dbhomeFree/bin/loadjava"
    elif [ -n "$(ls /opt/oracle/product/*/dbhome*/bin/loadjava 2>/dev/null | head -1)" ]; then
        loadjava_cmd=$(ls /opt/oracle/product/*/dbhome*/bin/loadjava 2>/dev/null | head -1)
    fi

    if [ -n "$loadjava_cmd" ]; then
        log_info "Using loadjava utility: $loadjava_cmd"
        log_info "Target schema: ${BAW_WORKSPACE_SCHEMA}"

        for jar_file in "$JAR_DIR"/*.jar; do
            if [ -f "$jar_file" ]; then
                local jar_name=$(basename "$jar_file")
                log_info "Loading JAR: $jar_name"

                if "$loadjava_cmd" -user "$connect_string" -resolve -force "$jar_file" > /tmp/loadjava_output.log 2>&1; then
                    log_success "Loaded: $jar_name"
                    ((jar_count++))
                else
                    log_warn "Failed to load: $jar_name"
                    head -10 /tmp/loadjava_output.log
                    ((failed_count++))
                fi
            fi
        done
    else
        log_warn "loadjava utility not found, skipping JAR loading"
        log_info "JAR files will need to be loaded manually or Java classes may not work"
        log_info "To load manually, use: loadjava -user schema/password@//host:port/service -resolve -force file.jar"
        return 0
    fi

    if [ $failed_count -gt 0 ]; then
        log_warn "Loaded $jar_count JAR files, $failed_count failed"
    else
        log_success "Loaded $jar_count JAR files successfully"
    fi
}

################################################################################
# Install Java classes into WORKSPACE schema
################################################################################
install_java_classes() {
    log_info "Installing Java classes into ${BAW_WORKSPACE_SCHEMA} schema..."

    if [ ! -d "$JAVA_DIR" ]; then
        log_warn "Java directory not found, skipping"
        return 0
    fi

    local java_count=0
    for java_file in "$JAVA_DIR"/*.java; do
        if [ -f "$java_file" ]; then
            local filename=$(basename "$java_file")
            log_info "Loading Java: $filename"

            # Create SQL wrapper to load Java source
            cat > /tmp/load_java.sql << EOF
SET SERVEROUTPUT ON
CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED "${filename%.java}" AS
$(cat "$java_file")
/
SHOW ERRORS JAVA SOURCE "${filename%.java}"
EXIT;
EOF

            # Execute as workspace schema user
            execute_sql_file "/tmp/load_java.sql" "Java class: $filename" "$BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_PASSWORD"
            ((java_count++))
        fi
    done

    log_success "Installed $java_count Java classes into ${BAW_WORKSPACE_SCHEMA}"
}

################################################################################
# Run migration scripts
################################################################################
run_migrations() {
    log_info "Running migration scripts..."

    if [ ! -d "$MIGRATION_DIR" ]; then
        log_warn "Migration directory not found, skipping"
        return 0
    fi

    local migration_count=0
    # Sort files numerically by prefix
    for sql_file in $(ls "$MIGRATION_DIR"/*.sql 2>/dev/null | sort -V); do
        if [ -f "$sql_file" ]; then
            local filename=$(basename "$sql_file")
            # Skip obsolete directory files
            if [[ "$filename" != _obsolete* ]]; then
                # Use execute_sql_with_vars for migrations (they may have substitution variables)
                execute_sql_with_vars "$sql_file" "Migration: $filename" || true
                ((migration_count++))
            fi
        fi
    done

    log_success "Processed $migration_count migration scripts"
}

################################################################################
# Install PL/SQL packages into WORKSPACE schema
################################################################################
install_packages() {
    log_info "Installing PL/SQL packages into ${BAW_WORKSPACE_SCHEMA} schema..."

    if [ ! -d "$PKGS_DIR" ]; then
        log_warn "Packages directory not found, skipping"
        return 0
    fi

    local pkg_count=0

    # First install all package specifications (.pks)
    log_info "Installing package specifications..."
    for pks_file in "$PKGS_DIR"/*.pks; do
        if [ -f "$pks_file" ]; then
            local filename=$(basename "$pks_file")
            # Execute as workspace schema user
            execute_sql_file "$pks_file" "Package spec: $filename" "$BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_PASSWORD" || true
            ((pkg_count++))
        fi
    done

    # Then install all package bodies (.pkb)
    log_info "Installing package bodies..."
    for pkb_file in "$PKGS_DIR"/*.pkb; do
        if [ -f "$pkb_file" ]; then
            local filename=$(basename "$pkb_file")
            # Execute as workspace schema user
            execute_sql_file "$pkb_file" "Package body: $filename" "$BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_PASSWORD" || true
        fi
    done

    log_success "Installed $pkg_count packages into ${BAW_WORKSPACE_SCHEMA}"
}

################################################################################
# Compile invalid objects in WORKSPACE schema
################################################################################
compile_invalid_objects() {
    log_info "Compiling invalid objects in ${BAW_WORKSPACE_SCHEMA} schema..."

    cat > /tmp/compile_invalid.sql << 'EOF'
SET SERVEROUTPUT ON
BEGIN
    FOR rec IN (
        SELECT object_type, object_name
        FROM user_objects
        WHERE status = 'INVALID'
        ORDER BY
            CASE object_type
                WHEN 'JAVA SOURCE' THEN 1
                WHEN 'JAVA CLASS' THEN 2
                WHEN 'TYPE' THEN 3
                WHEN 'PACKAGE' THEN 4
                WHEN 'PACKAGE BODY' THEN 5
                WHEN 'FUNCTION' THEN 6
                WHEN 'PROCEDURE' THEN 7
                WHEN 'TRIGGER' THEN 8
                WHEN 'VIEW' THEN 9
                ELSE 10
            END
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE 'ALTER ' || rec.object_type || ' ' || rec.object_name || ' COMPILE';
            DBMS_OUTPUT.PUT_LINE('Compiled: ' || rec.object_type || ' ' || rec.object_name);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('Failed to compile: ' || rec.object_type || ' ' || rec.object_name || ' - ' || SQLERRM);
        END;
    END LOOP;
END;
/

-- Show remaining invalid objects
SELECT object_type, object_name, status
FROM user_objects
WHERE status = 'INVALID'
ORDER BY object_type, object_name;

EXIT;
EOF

    # Execute as workspace schema user
    execute_sql_file "/tmp/compile_invalid.sql" "Compile invalid objects" "$BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_PASSWORD"
}

################################################################################
# Main
################################################################################
main() {
    # Show configuration
    echo ""
    echo "=============================================="
    echo " Configuration:"
    echo "=============================================="
    echo "  DB_HOST:              ${DB_HOST}"
    echo "  DB_PORT:              ${DB_PORT}"
    echo "  DB_SERVICE:           ${DB_SERVICE}"
    echo "  DB_ADMIN_USER:        ${DB_ADMIN_USER}"
    echo "  DB_PASSWORD:          ${DB_PASSWORD:+[SET]}"
    echo "  WORKSPACE_SCHEMA:     ${BAW_WORKSPACE_SCHEMA}"
    echo "  WORKSPACE_PASSWORD:   ${BAW_WORKSPACE_PASSWORD:+[SET]}"
    echo "  LIB_PASSWORD:         ${BAW_LIB_PASSWORD:+[SET]}"
    echo "  LIB_LOG_PASSWORD:     ${BAW_LIB_LOG_PASSWORD:+[SET]}"
    echo "  CONTAINER_NAME:       ${BAW_CONTAINER_NAME}"
    echo "  SCRIPT_DIR:           ${SCRIPT_DIR}"
    echo "=============================================="
    echo ""
    echo "Schema Structure:"
    echo "  - LIB schema:         Base tables (lib_users, etc.)"
    echo "  - LIB_LOG schema:     Audit/log tables"
    echo "  - ${BAW_WORKSPACE_SCHEMA}: Java, Packages, Views, Synonyms"
    echo "=============================================="
    echo ""

    check_prerequisites || exit 1

    echo ""
    log_info "Starting custom schema installation..."
    echo ""

    # Installation order matters:
    # 1. Download JAR dependencies (external libraries)
    # 2. Run migrations (creates LIB, LIB_LOG schemas and tables, grants, synonyms)
    # 3. Load JAR files into WORKSPACE schema
    # 4. Java classes into WORKSPACE schema
    # 5. Packages into WORKSPACE schema
    # 6. Compile any invalid objects in WORKSPACE schema

    local step=1
    local total_steps=6
    local failed_steps=0

    # Step 1: Download JAR dependencies (can run anytime)
    echo ""
    log_info "[$step/$total_steps] Downloading JAR dependencies..."
    if download_jar_dependencies; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 2: Run migrations FIRST (creates LIB, LIB_LOG, workspace schema, tables, grants)
    echo ""
    log_info "[$step/$total_steps] Running migrations (creates schemas, tables, grants)..."
    if run_migrations; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 3: Load JAR files into WORKSPACE schema (after workspace exists)
    echo ""
    log_info "[$step/$total_steps] Loading JAR files into ${BAW_WORKSPACE_SCHEMA}..."
    if load_jar_dependencies; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 4: Install Java classes into WORKSPACE schema
    echo ""
    log_info "[$step/$total_steps] Installing Java classes into ${BAW_WORKSPACE_SCHEMA}..."
    if install_java_classes; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 5: Install PL/SQL packages into WORKSPACE schema
    echo ""
    log_info "[$step/$total_steps] Installing PL/SQL packages into ${BAW_WORKSPACE_SCHEMA}..."
    if install_packages; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 6: Compile invalid objects in WORKSPACE schema
    echo ""
    log_info "[$step/$total_steps] Compiling invalid objects in ${BAW_WORKSPACE_SCHEMA}..."
    if compile_invalid_objects; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi

    echo ""
    echo "=============================================="
    if [ $failed_steps -eq 0 ]; then
        echo " Custom Schema Installation Complete!"
    else
        echo " Custom Schema Installation Complete (with $failed_steps warnings)"
    fi
    echo "=============================================="
    echo ""

    # Return non-zero if any step failed
    [ $failed_steps -eq 0 ]
}

main "$@"
