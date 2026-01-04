#!/bin/bash
#
# Container Startup Script
#

set -e

# Set TERM if not set (required for banner scripts)
export TERM="${TERM:-xterm}"

echo "=========================================="
echo "Oracle APEX Server Starting..."
echo "=========================================="

# Source utility functions if available
if [ -f /usr/baw/scripts/backbone/utils/common.sh ]; then
    source /usr/baw/scripts/backbone/utils/common.sh
fi

# Wait for database if configured
if [ "$BAW_STARTUP_WAIT_FOR_DB" = "true" ]; then
    echo "Waiting for Oracle Database..."

    MAX_WAIT=${BAW_STARTUP_DB_WAIT_TIMEOUT:-120}
    INTERVAL=${BAW_STARTUP_DB_WAIT_INTERVAL:-5}
    WAITED=0

    while [ $WAITED -lt $MAX_WAIT ]; do
        if echo "SELECT 1 FROM DUAL;" | sql -s ${BAW_DB_USER}/${BAW_DB_PASSWORD}@${BAW_DB_HOST}:${BAW_DB_PORT}/${BAW_DB_SERVICE} 2>/dev/null | grep -q "1"; then
            echo "Database is ready!"
            break
        fi
        echo "Waiting for database... ($WAITED/$MAX_WAIT seconds)"
        sleep $INTERVAL
        WAITED=$((WAITED + INTERVAL))
    done

    if [ $WAITED -ge $MAX_WAIT ]; then
        echo "WARNING: Database connection timeout"
    fi
fi

# Install APEX if configured (don't start ORDS/Tomcat yet - we'll do that in foreground)
if [ "$BAW_AUTO_INSTALL_APEX_ON_STARTUP" = "true" ]; then
    if [ -x /usr/local/bin/install-apex ]; then
        echo "Running APEX installation..."
        echo "==========================================="
        # Set flag to skip ORDS/Tomcat start in install-apex (we'll start it ourselves in foreground)
        export BAW_SKIP_ORDS_START=true
        # Run install-apex and capture exit code
        set +e
        /usr/local/bin/install-apex
        INSTALL_EXIT_CODE=$?
        set -e
        unset BAW_SKIP_ORDS_START
        echo "==========================================="
        if [ $INSTALL_EXIT_CODE -eq 0 ]; then
            echo "APEX installation completed successfully"
        else
            echo "APEX installation exited with code: $INSTALL_EXIT_CODE"
            echo "Check the output above for details"
        fi
    else
        echo "WARNING: install-apex not found or not executable"
    fi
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
        export JAVA_HOME=$(readlink -f /usr/bin/java | sed 's:/bin/java::')
        export JAVA_OPTS="-Xms512m -Xmx2g -Djava.security.egd=file:/dev/./urandom"
        echo "  CATALINA_HOME: $CATALINA_HOME"
        echo "  JAVA_HOME: $JAVA_HOME"
        echo ""
        echo "Tomcat running in foreground (PID 1)..."
        echo "  HTTP:  http://localhost:${BAW_HTTP_PORT:-8080}/ords"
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
    exec /opt/oracle/ords/bin/ords --config /opt/oracle/ords-config serve \
        --apex-images /tmp/i \
        --port ${BAW_HTTP_PORT:-8080} \
        --secure --https-port ${BAW_HTTPS_PORT:-9443} \
        --https-cert /opt/oracle/ssl/server.crt \
        --https-key /opt/oracle/ssl/server.key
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
