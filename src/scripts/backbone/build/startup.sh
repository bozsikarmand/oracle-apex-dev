#!/bin/bash
#
# Container Startup Script
#
# Passwords are read from Podman secrets at /run/secrets/
#

set -e

# Set TERM if not set (required for banner scripts)
export TERM="${TERM:-xterm}"

echo "=========================================="
echo "Oracle APEX Server Starting..."
echo "=========================================="

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source utility functions if available
if [ -f /usr/baw/scripts/backbone/utils/common.sh ]; then
    source /usr/baw/scripts/backbone/utils/common.sh
fi

################################################################################
# Load secrets from Podman secrets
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

# Load all secrets into environment variables and EXPORT them for subprocesses
echo "Loading secrets from /run/secrets/..."
export BAW_DB_PASSWORD=$(read_secret "db_password")
export BAW_APEX_ADMIN_PASSWORD=$(read_secret "apex_admin_password")
export BAW_APEX_PUBLIC_USER_PASSWORD=$(read_secret "apex_public_user_password")
export BAW_APEX_LISTENER_PASSWORD=$(read_secret "apex_listener_password")
export BAW_APEX_REST_PUBLIC_USER_PASSWORD=$(read_secret "apex_rest_public_user_password")
export BAW_DEV_PASSWORD=$(read_secret "dev_password")
export BAW_WORKSPACE_PASSWORD=$(read_secret "workspace_password")
export BAW_LIB_PASSWORD=$(read_secret "lib_password")
export BAW_LIB_LOG_PASSWORD=$(read_secret "lib_log_password")

# Also set ORACLE_PWD for Oracle database container compatibility
export ORACLE_PWD="$BAW_DB_PASSWORD"
export BAW_DB_PASS="$BAW_DB_PASSWORD"

if [ -z "$BAW_DB_PASSWORD" ]; then
    echo "WARNING: BAW_DB_PASSWORD not found in secrets"
fi

# Wait for database if configured
if [ "$BAW_STARTUP_WAIT_FOR_DB" = "true" ]; then
    echo "Waiting for Oracle Database..."

    MAX_WAIT=${BAW_STARTUP_DB_WAIT_TIMEOUT:-120}
    INTERVAL=${BAW_STARTUP_DB_WAIT_INTERVAL:-5}
    WAITED=0

    while [ "$WAITED" -lt "$MAX_WAIT" ]; do
        # Use /nolog with CONNECT to avoid password in ps output
        if printf 'CONNECT %s/%s@//%s:%s/%s\nSELECT 1 FROM DUAL;\nEXIT;\n' "$BAW_DB_USER" "$BAW_DB_PASSWORD" "$BAW_DB_HOST" "$BAW_DB_PORT" "$BAW_DB_SERVICE" | sql -s /nolog 2>/dev/null | grep -q "1"; then
            echo "Database is ready!"
            break
        fi
        echo "Waiting for database... ($WAITED/$MAX_WAIT seconds)"
        sleep "$INTERVAL"
        WAITED=$((WAITED + INTERVAL))
    done

    if [ "$WAITED" -ge "$MAX_WAIT" ]; then
        echo "WARNING: Database connection timeout"
    fi
fi

# NOTE: APEX is now installed in the DATABASE container
# See: src/scripts/database/startup/00_install_apex.sh
#
# This server container only needs to:
# 1. Configure ORDS (connect to DB where APEX is already installed)
# 2. Copy APEX static files (/i/) for web serving
# 3. Start Tomcat/ORDS

# Configure ORDS if not already configured
if [ "$BAW_AUTO_INSTALL_APEX_ON_STARTUP" = "true" ]; then
    if [ -x /usr/local/bin/install-ords ]; then
        echo "Configuring ORDS..."
        echo "==========================================="
        export BAW_SKIP_ORDS_START=true
        set +e
        /usr/local/bin/install-ords
        INSTALL_EXIT_CODE=$?
        set -e
        unset BAW_SKIP_ORDS_START
        echo "==========================================="
        if [ $INSTALL_EXIT_CODE -eq 0 ]; then
            echo "ORDS configuration completed successfully"
        else
            echo "ORDS configuration exited with code: $INSTALL_EXIT_CODE"
        fi
    elif [ -x /usr/local/bin/install-apex ]; then
        # Fallback to legacy install-apex script if install-ords doesn't exist
        echo "Running legacy APEX/ORDS installation..."
        echo "==========================================="
        export BAW_SKIP_ORDS_START=true
        set +e
        /usr/local/bin/install-apex
        INSTALL_EXIT_CODE=$?
        set -e
        unset BAW_SKIP_ORDS_START
        echo "==========================================="
    else
        echo "WARNING: No ORDS installation script found"
    fi
fi

# NOTE: Custom schema installation (JAR, Java, PL/SQL) now runs in the DATABASE container
# See: src/scripts/database/startup/01_install_custom_schema.sh
# This ensures loadjava utility is available (only in full Oracle Home, not Instant Client)

# Start health server in background (for container healthcheck on port 3000)
if command -v health-server &> /dev/null; then
    echo "Starting health server on port 3000 (background)..."
    health-server &
fi

# Start ORDS/Tomcat in FOREGROUND mode (PID 1)
# This ensures the container stays running and Tomcat doesn't get orphaned
echo "=========================================="
echo "Starting ORDS/Tomcat in foreground mode..."
echo "=========================================="

if [ "$BAW_ORDS_DEPLOYMENT_MODE" = "tomcat" ]; then
    TOMCAT_HOME="${BAW_TOMCAT_HOME:-/opt/tomcat}"
    if [ -x "${TOMCAT_HOME}/bin/catalina.sh" ]; then
        echo "Starting Tomcat (HTTPS on port ${BAW_HTTPS_PORT:-9443})..."
        export CATALINA_HOME="${TOMCAT_HOME}"
        JAVA_HOME=$(readlink -f /usr/bin/java | sed 's:/bin/java::')
        export JAVA_HOME
        export JAVA_OPTS="-Xms512m -Xmx2g -Djava.security.egd=file:/dev/./urandom"
        echo "  CATALINA_HOME: $CATALINA_HOME"
        echo "  JAVA_HOME: $JAVA_HOME"
        echo ""
        echo "Tomcat running in foreground (PID 1)..."
        echo "  HTTPS: https://localhost:${BAW_HTTPS_PORT:-9443}/ords"
        echo ""
        # Run Tomcat in foreground (catalina.sh run instead of startup.sh)
        # This keeps Tomcat as PID 1 and prevents orphaned process issues
        exec "${TOMCAT_HOME}/bin/catalina.sh" run
    else
        echo "ERROR: Tomcat not found at ${TOMCAT_HOME}"
        echo "Falling back to health server..."
    fi
elif [ -x "/usr/local/bin/start-ords-foreground" ]; then
    echo "Starting ORDS in foreground (HTTPS on port ${BAW_HTTPS_PORT:-9443})..."
    exec /usr/local/bin/start-ords-foreground
elif [ -x "/opt/oracle/ords/bin/ords" ]; then
    echo "Starting ORDS in foreground..."
    export _JAVA_OPTIONS="-Xms512m -Xmx1536m"
    # ORDS 25.4+ syntax: ords --config <path> serve [options]
    # --secure with --port sets HTTPS port (no separate --https-port option)
    exec /opt/oracle/ords/bin/ords --config /opt/oracle/ords-config serve \
        --apex-images /tmp/i \
        --secure \
        --port "${BAW_HTTPS_PORT:-9443}" \
        --certificate /opt/oracle/ssl/server.crt \
        --key /opt/oracle/ssl/server.key
fi

# Fallback: Start health server if ORDS/Tomcat not available
echo "Starting health server on port 3000..."

if command -v health-server &> /dev/null; then
    exec health-server
else
    # Fallback: keep container running with a simple loop
    echo "No health server available, running in minimal mode..."
    while true; do
        sleep 60
    done
fi
