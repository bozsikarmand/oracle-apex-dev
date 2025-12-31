#!/bin/bash
################################################################################
# Custom Schema Installation Script
# Installs Java classes, migration scripts, PL/SQL packages, and tables
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Log file for detailed output
LOG_FILE="/tmp/custom_schema_install.log"
echo "================================================================================" > "$LOG_FILE"
echo "Custom Schema Installation Log - $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
echo "================================================================================" >> "$LOG_FILE"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Logging functions - output to both console and log file
log_info() {
    local msg="[INFO] $1"
    echo -e "${BLUE}${msg}${NC}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${msg}" >> "$LOG_FILE"
}
log_success() {
    local msg="[SUCCESS] $1"
    echo -e "${GREEN}${msg}${NC}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${msg}" >> "$LOG_FILE"
}
log_error() {
    local msg="[ERROR] $1"
    echo -e "${RED}${msg}${NC}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${msg}" >> "$LOG_FILE"
}
log_warn() {
    local msg="[WARN] $1"
    echo -e "${YELLOW}${msg}${NC}"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] ${msg}" >> "$LOG_FILE"
}
# Log to file only (for verbose output)
log_verbose() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Configuration from environment
# Supports both BAW_ (container runtime) and ENV_ (.env file) prefixes
DB_HOST="${BAW_DB_HOST:-${ENV_IP_DB_SERVER:-oracle-db}}"
DB_PORT="${BAW_DB_PORT:-${ENV_DB_PORT_LISTENER:-1521}}"
DB_SERVICE="${BAW_DB_SERVICE:-${ENV_DB_SERVICE:-FREEPDB1}}"
DB_ADMIN_USER="${BAW_DB_ADMIN_USER:-${ENV_DB_ADMIN_USER:-system}}"
DB_PASSWORD="${BAW_DB_PASSWORD:-${ENV_DB_PASSWORD:-}}"
# SYS password for SYSDBA operations (defaults to DB_PASSWORD if not set)
SYS_PASSWORD="${BAW_SYS_PASSWORD:-${ENV_SYS_PASSWORD:-${DB_PASSWORD}}}"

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
POST_INSTALL_DIR="${SCRIPT_DIR}/post-install"

# JAR download directory
JAR_DIR="/tmp/oracle_jars"

# Java JAR dependencies required for custom Java classes
# IMPORTANT: These are the working versions from apex-post-install.sh
#
# Key differences from previous attempt:
# - JAR loading: loadjava -v -thin -user (NO -r resolve flag)
# - Java source: loadjava -v -thin -r -user (WITH -r resolve flag)
# - Bouncy Castle: version 1.83 (latest)
# - Univocity: com.sonofab1rd fork version 2.10.2 (not com.univocity 2.9.1)
JAR_FILES=(
    # --- Bouncy Castle (Cryptography) - version 1.83 ---
    "https://repo1.maven.org/maven2/org/bouncycastle/bcprov-jdk15to18/1.83/bcprov-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcutil-jdk15to18/1.83/bcutil-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpkix-jdk15to18/1.83/bcpkix-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcmail-jdk15to18/1.83/bcmail-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bcpg-jdk15to18/1.83/bcpg-jdk15to18-1.83.jar"
    "https://repo1.maven.org/maven2/org/bouncycastle/bctls-jdk15to18/1.83/bctls-jdk15to18-1.83.jar"

    # --- Cryptacular (Passay dependency) ---
    "https://repo1.maven.org/maven2/org/cryptacular/cryptacular/1.2.7/cryptacular-1.2.7.jar"

    # --- Passay (Password Policy) ---
    "https://repo1.maven.org/maven2/org/passay/passay/1.6.6/passay-1.6.6.jar"

    # --- Maxmind (GeoIP) ---
    "https://repo1.maven.org/maven2/com/maxmind/db/maxmind-db/2.1.0/maxmind-db-2.1.0.jar"

    # --- Univocity (sonofab1rd fork for browscap compatibility) ---
    "https://repo1.maven.org/maven2/com/sonofab1rd/univocity-parsers/2.10.2/univocity-parsers-2.10.2.jar"

    # --- browscap-java ---
    "https://repo1.maven.org/maven2/com/blueconic/browscap-java/1.5.1/browscap-java-1.5.1.jar"

    # --- SLF4J-API (Logging API) ---
    "https://repo1.maven.org/maven2/org/slf4j/slf4j-api/1.7.36/slf4j-api-1.7.36.jar"

    # --- SLF4J-NOP (Logging Implementation - no-op to silence warnings) ---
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
# Execute SQL file as SYSDBA (for privileged operations like GRANT on SYS objects)
# This function connects as SYS AS SYSDBA using OS authentication or password
################################################################################
execute_sql_as_sysdba() {
    local sql_file="$1"
    local description="$2"

    if [ ! -f "$sql_file" ]; then
        log_warn "SQL file not found: $sql_file"
        return 1
    fi

    log_info "Executing as SYSDBA: $description"

    # Substitution variable values
    local workspace_schema="${BAW_WORKSPACE_SCHEMA}"

    # Create wrapper with variable definitions
    cat > /tmp/sql_wrapper_sysdba.sql << EOF
-- Define substitution variables
DEFINE workspace_schema = '${workspace_schema}'

SET FEEDBACK ON
SET SERVEROUTPUT ON SIZE UNLIMITED
WHENEVER SQLERROR CONTINUE

@${sql_file}

COMMIT;
EXIT;
EOF

    # Try different SYSDBA connection methods:
    # 1. If running inside Oracle container with ORACLE_SID set, use OS authentication
    # 2. Otherwise, use SYS with password via network

    local sysdba_result=1

    # Method 1: OS authentication (inside container with ORACLE_SID)
    if [ -n "$ORACLE_SID" ] && [ -n "$ORACLE_HOME" ]; then
        log_info "  Connecting as SYSDBA via OS authentication (ORACLE_SID=$ORACLE_SID)"
        if [ "$SQL_CMD" = "sql" ]; then
            sql -s "/ as sysdba" @/tmp/sql_wrapper_sysdba.sql > /tmp/sql_output.log 2>&1
        else
            sqlplus -s "/ as sysdba" @/tmp/sql_wrapper_sysdba.sql > /tmp/sql_output.log 2>&1
        fi
        sysdba_result=$?
    fi

    # Method 2: Network connection with SYS password (if Method 1 failed or not available)
    if [ $sysdba_result -ne 0 ]; then
        # SYS password - try environment variable or same as DB_PASSWORD
        local sys_password="${SYS_PASSWORD:-${DB_PASSWORD}}"

        log_info "  Connecting as SYSDBA via network (SYS user)"
        if [ "$SQL_CMD" = "sql" ]; then
            sql -s "sys/${sys_password}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba" @/tmp/sql_wrapper_sysdba.sql > /tmp/sql_output.log 2>&1
        else
            sqlplus -s "sys/${sys_password}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE} as sysdba" @/tmp/sql_wrapper_sysdba.sql > /tmp/sql_output.log 2>&1
        fi
        sysdba_result=$?
    fi

    if [ $sysdba_result -ne 0 ]; then
        log_error "Failed: $description"
        cat /tmp/sql_output.log
        return 1
    fi

    # Check for ORA- errors in output (but ignore ORA-01927 which means already granted)
    if grep -q "ORA-" /tmp/sql_output.log | grep -v "ORA-01927"; then
        log_warn "SQL warnings in: $description"
        grep "ORA-" /tmp/sql_output.log | grep -v "ORA-01927"
    fi

    log_success "SYSDBA operation completed: $description"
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

        # Load JARs in order (array maintains order)
        # Using: loadjava -v -thin -user (NO -r resolve for JARs!)
        # This matches the working apex-post-install.sh approach
        # -v = verbose
        # -thin = use thin JDBC driver
        # -user = connection string
        # NOTE: -r (resolve) is NOT used for JARs - only for Java source files
        for jar_url in "${JAR_FILES[@]}"; do
            local jar_name=$(basename "$jar_url")
            local jar_file="${JAR_DIR}/${jar_name}"

            if [ -f "$jar_file" ]; then
                log_info "Loading JAR: $jar_name"
                log_verbose "======== loadjava output for $jar_name ========"
                log_verbose "Command: $loadjava_cmd -v -thin -user [connect_string] $jar_file"

                if "$loadjava_cmd" -v -thin -user "$connect_string" "$jar_file" 2>&1 | tee -a "$LOG_FILE"; then
                    log_success "Loaded: $jar_name"
                    ((jar_count++))
                else
                    # Check if classes were loaded despite errors (partial success)
                    if grep -q "classes loaded" "$LOG_FILE" 2>/dev/null || \
                       grep -q "created" "$LOG_FILE" 2>/dev/null; then
                        log_success "Loaded: $jar_name (with warnings)"
                        ((jar_count++))
                    else
                        log_warn "Failed to load: $jar_name"
                        ((failed_count++))
                    fi
                fi
                log_verbose "======== end loadjava output for $jar_name ========"
            else
                log_warn "JAR file not found: $jar_file"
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
# Using loadjava -v -thin -r -user (WITH -r resolve flag for Java sources)
# This matches the working apex-post-install.sh approach
################################################################################
install_java_classes() {
    log_info "Installing Java classes into ${BAW_WORKSPACE_SCHEMA} schema..."

    if [ ! -d "$JAVA_DIR" ]; then
        log_warn "Java directory not found, skipping"
        return 0
    fi

    # Ensure all Java files are readable (fix permission issues from volume mounts)
    log_verbose "Ensuring Java files are readable..."
    chmod -f 644 "$JAVA_DIR"/*.java 2>/dev/null || true

    local java_count=0
    local failed_count=0
    local connect_string="${BAW_WORKSPACE_SCHEMA}/${BAW_WORKSPACE_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}"

    # Check if loadjava is available
    local loadjava_cmd=""
    if command -v loadjava &> /dev/null; then
        loadjava_cmd="loadjava"
    elif [ -f "$ORACLE_HOME/bin/loadjava" ]; then
        loadjava_cmd="$ORACLE_HOME/bin/loadjava"
    elif [ -f "/opt/oracle/product/23ai/dbhomeFree/bin/loadjava" ]; then
        loadjava_cmd="/opt/oracle/product/23ai/dbhomeFree/bin/loadjava"
    elif [ -n "$(ls /opt/oracle/product/*/dbhome*/bin/loadjava 2>/dev/null | head -1)" ]; then
        loadjava_cmd=$(ls /opt/oracle/product/*/dbhome*/bin/loadjava 2>/dev/null | head -1)
    fi

    if [ -n "$loadjava_cmd" ]; then
        # Use loadjava for .java files WITHOUT -r (resolve) flag
        # The -r flag can hang if dependencies take too long to resolve
        # COMPILE_SCHEMA will handle resolution after all sources are loaded
        log_info "Using loadjava -v -thin -user for Java sources..."

        for java_file in "$JAVA_DIR"/*.java; do
            if [ -f "$java_file" ]; then
                local filename=$(basename "$java_file")
                log_info "Loading Java source: $filename"
                log_verbose "======== loadjava output for $filename ========"
                log_verbose "Command: $loadjava_cmd -v -thin -user [connect_string] $java_file"

                # -v = verbose
                # -thin = use thin JDBC driver
                # -user = connection string
                # NOTE: -r (resolve) is NOT used - it can hang on complex dependencies
                # COMPILE_SCHEMA will resolve dependencies after loading
                if "$loadjava_cmd" -v -thin -user "$connect_string" "$java_file" 2>&1 | tee -a "$LOG_FILE"; then
                    log_success "Loaded: $filename"
                    ((java_count++))
                else
                    log_warn "Failed to load: $filename"
                    ((failed_count++))
                fi
                log_verbose "======== end loadjava output for $filename ========"

                # Recompile schema objects after each Java file (like apex-post-install.sh)
                # Using DBMS_UTILITY.COMPILE_SCHEMA instead of SYS.UTL_RECOMP
                # because UTL_RECOMP requires SYSDBA privileges
                log_info "Recompiling schema objects..."
                log_verbose "======== COMPILE_SCHEMA output for $filename ========"
                cat > /tmp/recomp.sql << EOF
SET SERVEROUTPUT ON
BEGIN
    DBMS_OUTPUT.PUT_LINE('Recompiling schema objects for ${BAW_WORKSPACE_SCHEMA}');
    DBMS_UTILITY.COMPILE_SCHEMA(schema => '${BAW_WORKSPACE_SCHEMA}', compile_all => FALSE);
    DBMS_OUTPUT.PUT_LINE('Recompilation completed');
END;
/
EXIT;
EOF
                if [ "$SQL_CMD" = "sql" ]; then
                    sql -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/recomp.sql 2>&1 | tee -a "$LOG_FILE"
                else
                    sqlplus -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/recomp.sql 2>&1 | tee -a "$LOG_FILE"
                fi
                log_verbose "======== end COMPILE_SCHEMA output for $filename ========"
            fi
        done
    else
        # Fallback to SQL method if loadjava not available
        log_warn "loadjava not found, using SQL method..."
        for java_file in "$JAVA_DIR"/*.java; do
            if [ -f "$java_file" ]; then
                local filename=$(basename "$java_file")
                local classname="${filename%.java}"
                log_info "Loading Java source: $filename (SQL method)"

                # Create SQL wrapper to load Java source
                cat > /tmp/load_java.sql << EOF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED "${classname}" AS
$(cat "$java_file")
/

SHOW ERRORS JAVA SOURCE "${classname}"

-- Recompile schema (using DBMS_UTILITY instead of UTL_RECOMP which requires SYSDBA)
BEGIN
    DBMS_UTILITY.COMPILE_SCHEMA(schema => '${BAW_WORKSPACE_SCHEMA}', compile_all => FALSE);
END;
/

EXIT;
EOF

                # Execute as workspace schema user
                execute_sql_file "/tmp/load_java.sql" "Java class: $filename" "$BAW_WORKSPACE_SCHEMA" "$BAW_WORKSPACE_PASSWORD"
                ((java_count++))
            fi
        done
    fi

    echo ""
    if [ $failed_count -gt 0 ]; then
        log_warn "Installed $java_count Java classes, $failed_count failed"
    else
        log_success "Installed $java_count Java classes into ${BAW_WORKSPACE_SCHEMA}"
    fi
}

################################################################################
# Run migration scripts
# Note: Scripts starting with 00_ require SYSDBA privileges (e.g., GRANT on SYS objects)
################################################################################
run_migrations() {
    log_info "Running migration scripts..."

    if [ ! -d "$MIGRATION_DIR" ]; then
        log_warn "Migration directory not found, skipping"
        return 0
    fi

    # Ensure all SQL files are readable (fix permission issues from volume mounts)
    # This is needed because files created outside the container may have restrictive permissions
    log_verbose "Ensuring SQL files are readable..."
    chmod -f 644 "$MIGRATION_DIR"/*.sql 2>/dev/null || true

    local migration_count=0
    local sysdba_count=0
    # Sort files numerically by prefix
    for sql_file in $(ls "$MIGRATION_DIR"/*.sql 2>/dev/null | sort -V); do
        if [ -f "$sql_file" ]; then
            local filename=$(basename "$sql_file")
            # Skip obsolete directory files
            if [[ "$filename" != _obsolete* ]]; then
                # Check if script requires SYSDBA privileges
                # Scripts starting with 00_ contain GRANT on SYS objects
                if [[ "$filename" == 00_* ]]; then
                    log_info "Script $filename requires SYSDBA privileges"
                    execute_sql_as_sysdba "$sql_file" "Migration (SYSDBA): $filename" || true
                    ((sysdba_count++))
                else
                    # Use execute_sql_with_vars for regular migrations
                    execute_sql_with_vars "$sql_file" "Migration: $filename" || true
                fi
                ((migration_count++))
            fi
        fi
    done

    if [ $sysdba_count -gt 0 ]; then
        log_success "Processed $migration_count migration scripts ($sysdba_count as SYSDBA)"
    else
        log_success "Processed $migration_count migration scripts"
    fi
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

    # Ensure all package files are readable (fix permission issues from volume mounts)
    log_verbose "Ensuring package files are readable..."
    chmod -f 644 "$PKGS_DIR"/*.pks "$PKGS_DIR"/*.pkb 2>/dev/null || true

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
# Run post-install scripts (grants that depend on packages existing)
################################################################################
run_post_install() {
    log_info "Running post-install scripts..."

    if [ ! -d "$POST_INSTALL_DIR" ]; then
        log_info "No post-install directory found, skipping"
        return 0
    fi

    # Ensure all post-install files are readable (fix permission issues from volume mounts)
    log_verbose "Ensuring post-install files are readable..."
    chmod -f 644 "$POST_INSTALL_DIR"/*.sql 2>/dev/null || true

    local script_count=0
    # Sort files numerically by prefix
    for sql_file in $(ls "$POST_INSTALL_DIR"/*.sql 2>/dev/null | sort -V); do
        if [ -f "$sql_file" ]; then
            local filename=$(basename "$sql_file")
            # Use execute_sql_with_vars for post-install scripts (they may have substitution variables)
            execute_sql_with_vars "$sql_file" "Post-install: $filename" || true
            ((script_count++))
        fi
    done

    if [ $script_count -eq 0 ]; then
        log_info "No post-install scripts found"
    else
        log_success "Processed $script_count post-install scripts"
    fi
}

################################################################################
# Compile invalid objects in WORKSPACE schema
# Using DBMS_UTILITY.COMPILE_SCHEMA instead of UTL_RECOMP (which requires SYSDBA)
################################################################################
compile_invalid_objects() {
    log_info "Final recompilation of all invalid objects in ${BAW_WORKSPACE_SCHEMA} schema..."

    cat > /tmp/compile_invalid.sql << EOF
SET SERVEROUTPUT ON SIZE UNLIMITED

BEGIN
    DBMS_OUTPUT.PUT_LINE('Final recompilation of all invalid objects');
    -- Using DBMS_UTILITY.COMPILE_SCHEMA instead of SYS.UTL_RECOMP
    -- because UTL_RECOMP requires SYSDBA privileges
    DBMS_UTILITY.COMPILE_SCHEMA(schema => '${BAW_WORKSPACE_SCHEMA}', compile_all => FALSE);
    DBMS_OUTPUT.PUT_LINE('Final recompilation completed');

    -- Check for remaining invalid objects
    DECLARE
        v_invalid_count NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_invalid_count
        FROM dba_objects
        WHERE owner = UPPER('${BAW_WORKSPACE_SCHEMA}')
        AND status = 'INVALID';

        IF v_invalid_count > 0 THEN
            DBMS_OUTPUT.PUT_LINE('WARNING: ' || v_invalid_count || ' objects remain invalid after recompilation');
        ELSE
            DBMS_OUTPUT.PUT_LINE('All objects are valid after recompilation');
        END IF;
    END;
END;
/

-- Show remaining invalid objects (if any)
SELECT object_type, object_name, status
FROM dba_objects
WHERE owner = UPPER('${BAW_WORKSPACE_SCHEMA}')
AND status = 'INVALID'
ORDER BY object_type, object_name;

EXIT;
EOF

    # Execute as admin user (system) - DBMS_UTILITY.COMPILE_SCHEMA doesn't require SYSDBA
    if [ "$SQL_CMD" = "sql" ]; then
        sql -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/compile_invalid.sql > /tmp/sql_output.log 2>&1
    else
        sqlplus -s "${DB_ADMIN_USER}/${DB_PASSWORD}@//${DB_HOST}:${DB_PORT}/${DB_SERVICE}" @/tmp/compile_invalid.sql > /tmp/sql_output.log 2>&1
    fi

    local result=$?

    # Show output
    cat /tmp/sql_output.log

    # Check for remaining invalid objects in output
    if grep -q "All objects are valid" /tmp/sql_output.log 2>/dev/null; then
        log_success "All objects compiled successfully"
    elif grep -q "objects remain invalid" /tmp/sql_output.log 2>/dev/null; then
        log_warn "Some objects remain invalid - check output above"
    fi

    return $result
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
    echo "  SYS_PASSWORD:         ${SYS_PASSWORD:+[SET]} (for SYSDBA operations)"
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
    # 6. Post-install scripts (grants that depend on packages existing)
    # 7. Compile any invalid objects in WORKSPACE schema

    local step=1
    local total_steps=7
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

    # Step 6: Run post-install scripts (grants that depend on packages)
    echo ""
    log_info "[$step/$total_steps] Running post-install scripts..."
    if run_post_install; then
        log_success "Step $step completed"
    else
        log_error "Step $step failed"
        ((failed_steps++))
    fi
    ((step++))

    # Step 7: Compile invalid objects in WORKSPACE schema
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
    echo "Detailed log file: $LOG_FILE"
    echo ""

    # Log summary to file
    log_verbose "================================================================================"
    log_verbose "Installation completed at $(date '+%Y-%m-%d %H:%M:%S')"
    log_verbose "Failed steps: $failed_steps"
    log_verbose "================================================================================"

    # Return non-zero if any step failed
    [ $failed_steps -eq 0 ]
}

main "$@"
