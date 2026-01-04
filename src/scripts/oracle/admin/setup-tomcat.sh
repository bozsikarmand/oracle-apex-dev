#!/bin/bash
################################################################################
# Apache Tomcat Installation and Configuration for ORDS
# Deploys ORDS.war into Tomcat as alternative to standalone ORDS
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Source colors and logging
if [ -f "$SCRIPT_DIR/../../backbone/utils/colors.sh" ]; then
    source "$SCRIPT_DIR/../../backbone/utils/colors.sh"
fi
if [ -f "$SCRIPT_DIR/../../backbone/utils/logging.sh" ]; then
    source "$SCRIPT_DIR/../../backbone/utils/logging.sh"
else
    log_info() { echo "[INFO] $1"; }
    log_success() { echo "[SUCCESS] $1"; }
    log_error() { echo "[ERROR] $1"; }
    log_warn() { echo "[WARN] $1"; }
fi

################################################################################
# Configuration
################################################################################
TOMCAT_VERSION="${BAW_TOMCAT_VERSION:-10.1.50}"
TOMCAT_MAJOR_VERSION="${TOMCAT_VERSION%%.*}"
TOMCAT_HOME="${BAW_TOMCAT_HOME:-/opt/tomcat}"
TOMCAT_USER="${BAW_TOMCAT_USER:-tomcat}"

ORDS_HOME="${BAW_ORDS_HOME:-/opt/oracle/ords}"
ORDS_CONFIG="${BAW_ORDS_CONFIG:-/opt/oracle/ords-config}"
ORDS_WAR="${ORDS_HOME}/ords.war"

SSL_DIR="${BAW_SSL_DIR:-/opt/oracle/ssl}"
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"
HTTP_PORT="${BAW_HTTP_PORT:-8080}"
SHUTDOWN_PORT="${BAW_TOMCAT_SHUTDOWN_PORT:-8005}"

################################################################################
# Banner
################################################################################
echo ""
echo "=============================================="
echo " Apache Tomcat Setup for ORDS"
echo "=============================================="
echo ""
echo "Configuration:"
echo "  Tomcat Version: ${TOMCAT_VERSION}"
echo "  Tomcat Home: ${TOMCAT_HOME}"
echo "  ORDS Home: ${ORDS_HOME}"
echo "  HTTP Port: ${HTTP_PORT}"
echo "  HTTPS Port: ${HTTPS_PORT}"
echo ""

################################################################################
# Check prerequisites
################################################################################
check_prerequisites() {
    log_info "Checking prerequisites..."

    # Check for Java
    if ! command -v java &> /dev/null; then
        log_error "Java is not installed"
        return 1
    fi

    # Get Java version, filtering out JAVA_TOOL_OPTIONS noise
    local java_version_output=$(java -version 2>&1 | grep -i "version" | head -1)
    local java_version=$(echo "$java_version_output" | sed -n 's/.*version "\([0-9]*\).*/\1/p')

    # Fallback if parsing fails
    if [ -z "$java_version" ] || ! [[ "$java_version" =~ ^[0-9]+$ ]]; then
        java_version=$(java -version 2>&1 | grep -oP '(?<=version ")[0-9]+' | head -1)
    fi

    log_info "Java version: $java_version"

    if [ -z "$java_version" ] || [ "$java_version" -lt 11 ]; then
        log_error "Java 11 or higher is required (detected: $java_version)"
        return 1
    fi

    # Check for ORDS installation
    if [ ! -d "$ORDS_HOME" ]; then
        log_error "ORDS not found at $ORDS_HOME"
        log_info "Please run download-apex first"
        return 1
    fi

    # Check for ORDS WAR file
    if [ ! -f "$ORDS_WAR" ]; then
        log_warn "ords.war not found at $ORDS_WAR"
        log_info "Looking for war file in ORDS directory..."

        # Search for war file
        local war_file=$(find "$ORDS_HOME" -name "ords.war" 2>/dev/null | head -1)
        if [ -n "$war_file" ]; then
            ORDS_WAR="$war_file"
            log_info "Found: $ORDS_WAR"
        else
            log_error "ords.war not found in ORDS installation"
            return 1
        fi
    fi

    log_success "Prerequisites check passed"
    return 0
}

################################################################################
# Download and install Tomcat
################################################################################
install_tomcat() {
    log_info "Installing Apache Tomcat ${TOMCAT_VERSION}..."

    # Create Tomcat directory
    mkdir -p "${TOMCAT_HOME}"

    # Download Tomcat - try multiple sources
    local tomcat_archive="/tmp/tomcat-${TOMCAT_VERSION}.tar.gz"
    local download_success=false

    # Source 1: Apache downloads (current releases)
    local tomcat_url="https://downloads.apache.org/tomcat/tomcat-${TOMCAT_MAJOR_VERSION}/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz"
    log_info "Trying primary source: $tomcat_url"

    if curl -sfL -o "$tomcat_archive" "$tomcat_url" && file "$tomcat_archive" | grep -q "gzip"; then
        log_success "Download complete (primary)"
        download_success=true
    else
        rm -f "$tomcat_archive"
        log_warn "Primary download failed or not a valid archive"

        # Source 2: Apache archive (older releases)
        tomcat_url="https://archive.apache.org/dist/tomcat/tomcat-${TOMCAT_MAJOR_VERSION}/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz"
        log_info "Trying archive: $tomcat_url"

        if curl -sfL -o "$tomcat_archive" "$tomcat_url" && file "$tomcat_archive" | grep -q "gzip"; then
            log_success "Download complete (archive)"
            download_success=true
        else
            rm -f "$tomcat_archive"
            log_warn "Archive download failed"

            # Source 3: dlcdn mirror
            tomcat_url="https://dlcdn.apache.org/tomcat/tomcat-${TOMCAT_MAJOR_VERSION}/v${TOMCAT_VERSION}/bin/apache-tomcat-${TOMCAT_VERSION}.tar.gz"
            log_info "Trying dlcdn mirror: $tomcat_url"

            if curl -sfL -o "$tomcat_archive" "$tomcat_url" && file "$tomcat_archive" | grep -q "gzip"; then
                log_success "Download complete (dlcdn)"
                download_success=true
            else
                rm -f "$tomcat_archive"
                log_error "All download sources failed for Tomcat ${TOMCAT_VERSION}"
                log_error "Please check if version ${TOMCAT_VERSION} exists"
                return 1
            fi
        fi
    fi

    # Verify download
    if [ ! -f "$tomcat_archive" ]; then
        log_error "Tomcat archive not found after download"
        return 1
    fi

    # Extract
    log_info "Extracting Tomcat..."
    if ! tar xzf "$tomcat_archive" -C "${TOMCAT_HOME}" --strip-components=1; then
        log_error "Failed to extract Tomcat archive"
        rm -f "$tomcat_archive"
        return 1
    fi

    # Cleanup
    rm -f "$tomcat_archive"

    # Set permissions
    chmod +x "${TOMCAT_HOME}/bin/"*.sh

    log_success "Tomcat installed to ${TOMCAT_HOME}"
}

################################################################################
# Configure Tomcat for ORDS
################################################################################
configure_tomcat() {
    log_info "Configuring Tomcat for ORDS..."

    # Always use the original ORDS config directory directly
    # This is simpler and more reliable than copying files
    local config_dir="${ORDS_CONFIG}"

    # Verify ORDS config exists
    if [ -f "${ORDS_CONFIG}/databases/default/pool.xml" ]; then
        log_success "ORDS configuration found at ${ORDS_CONFIG}"
    else
        log_warn "ORDS pool.xml not found at ${ORDS_CONFIG}/databases/default/pool.xml"
        log_info "ORDS may not have been fully configured yet"
    fi

    # Create context.xml for ORDS - always point to the original ORDS config
    mkdir -p "${TOMCAT_HOME}/conf/Catalina/localhost"

    log_info "ORDS config.dir will be: ${config_dir}"

    # Use the WAR file directly - Tomcat will extract it automatically
    # Using docBase pointing to the WAR file instead of extracted directory
    # avoids issues with incomplete extraction
    cat > "${TOMCAT_HOME}/conf/Catalina/localhost/ords.xml" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<Context docBase="\${catalina.home}/webapps/ords.war" path="/ords" unpackWAR="true" reloadable="false">
    <Parameter name="config.dir" value="${config_dir}" override="false"/>
</Context>
EOF

    # Create context for APEX static files (images, CSS, JS) at /i/ path
    # APEX expects static files to be served from /i/ URL
    local apex_images="${BAW_APEX_IMAGES:-/tmp/i}"
    log_info "Configuring APEX images context at /i/ -> ${apex_images}"

    cat > "${TOMCAT_HOME}/conf/Catalina/localhost/i.xml" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<Context docBase="${apex_images}" path="/i">
    <!-- Oracle APEX static files (images, CSS, JavaScript) -->
</Context>
EOF

    # CRITICAL: Create setenv.sh with ORDS config path as Java system property
    # ORDS in WAR mode requires -Dconfig.url to find the configuration directory
    # Context parameters alone are NOT sufficient for ORDS to locate pools
    log_info "Creating setenv.sh with ORDS configuration..."

    cat > "${TOMCAT_HOME}/bin/setenv.sh" << EOF
#!/bin/bash
# ORDS configuration directory - REQUIRED for ORDS WAR deployment
# Without this, ORDS will report "No pools configured yet"
export CATALINA_OPTS="\${CATALINA_OPTS} -Dconfig.url=${config_dir}"
export CATALINA_OPTS="\${CATALINA_OPTS} -Xms512m -Xmx2g"
export CATALINA_OPTS="\${CATALINA_OPTS} -Djava.security.egd=file:/dev/./urandom"
EOF
    chmod +x "${TOMCAT_HOME}/bin/setenv.sh"

    log_success "Tomcat configured for ORDS"
}

################################################################################
# Deploy ORDS WAR
################################################################################
deploy_ords_war() {
    log_info "Deploying ORDS.war to Tomcat..."

    # Create webapps directory if not exists
    mkdir -p "${TOMCAT_HOME}/webapps"

    # Remove old deployment if exists (both WAR and extracted directory)
    rm -rf "${TOMCAT_HOME}/webapps/ords"
    rm -f "${TOMCAT_HOME}/webapps/ords.war"

    # Verify source WAR file exists and is valid
    if [ ! -f "$ORDS_WAR" ]; then
        log_error "Source ORDS WAR not found: $ORDS_WAR"
        return 1
    fi

    # Check WAR file integrity (must be a valid ZIP/JAR)
    if ! unzip -tq "$ORDS_WAR" > /dev/null 2>&1; then
        log_error "ORDS WAR file is corrupt: $ORDS_WAR"
        log_error "Please re-download ORDS"
        return 1
    fi

    # Copy WAR file
    cp "$ORDS_WAR" "${TOMCAT_HOME}/webapps/ords.war"

    # Verify copy was successful
    if [ ! -f "${TOMCAT_HOME}/webapps/ords.war" ]; then
        log_error "Failed to copy ORDS WAR to Tomcat webapps"
        return 1
    fi

    local war_size=$(du -h "${TOMCAT_HOME}/webapps/ords.war" | cut -f1)
    log_success "ORDS.war deployed to ${TOMCAT_HOME}/webapps/ (${war_size})"
}

################################################################################
# Configure SSL for Tomcat
################################################################################
configure_tomcat_ssl() {
    log_info "Configuring SSL for Tomcat..."

    # Check for SSL certificates
    if [ ! -f "${SSL_DIR}/server.crt" ] || [ ! -f "${SSL_DIR}/server.key" ]; then
        log_warn "SSL certificates not found in ${SSL_DIR}"
        log_info "Run setup-ssl first to generate certificates"
        return 1
    fi

    # Create keystore from existing certificates
    log_info "Creating PKCS12 keystore from certificates..."

    openssl pkcs12 -export \
        -in "${SSL_DIR}/server.crt" \
        -inkey "${SSL_DIR}/server.key" \
        -out "${TOMCAT_HOME}/conf/keystore.p12" \
        -name tomcat \
        -passout pass:changeit

    chmod 600 "${TOMCAT_HOME}/conf/keystore.p12"

    # Update server.xml with SSL configuration
    log_info "Updating server.xml with SSL connector..."

    # Backup original
    cp "${TOMCAT_HOME}/conf/server.xml" "${TOMCAT_HOME}/conf/server.xml.bak"

    # Create new server.xml with SSL
    cat > "${TOMCAT_HOME}/conf/server.xml" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<Server port="${SHUTDOWN_PORT}" shutdown="SHUTDOWN">
  <Listener className="org.apache.catalina.startup.VersionLoggerListener" />
  <Listener className="org.apache.catalina.core.AprLifecycleListener" SSLEngine="on" />
  <Listener className="org.apache.catalina.core.JreMemoryLeakPreventionListener" />
  <Listener className="org.apache.catalina.mbeans.GlobalResourcesLifecycleListener" />
  <Listener className="org.apache.catalina.core.ThreadLocalLeakPreventionListener" />

  <GlobalNamingResources>
    <Resource name="UserDatabase" auth="Container"
              type="org.apache.catalina.UserDatabase"
              description="User database that can be updated and saved"
              factory="org.apache.catalina.users.MemoryUserDatabaseFactory"
              pathname="conf/tomcat-users.xml" />
  </GlobalNamingResources>

  <Service name="Catalina">

    <!-- HTTP Connector (optional, can be disabled) -->
    <Connector port="${HTTP_PORT}" protocol="HTTP/1.1"
               connectionTimeout="20000"
               redirectPort="${HTTPS_PORT}"
               maxThreads="150" />

    <!-- HTTPS Connector -->
    <Connector port="${HTTPS_PORT}" protocol="org.apache.coyote.http11.Http11NioProtocol"
               maxThreads="150" SSLEnabled="true"
               scheme="https" secure="true">
        <SSLHostConfig>
            <Certificate certificateKeystoreFile="conf/keystore.p12"
                         certificateKeystorePassword="changeit"
                         certificateKeystoreType="PKCS12" />
        </SSLHostConfig>
    </Connector>

    <Engine name="Catalina" defaultHost="localhost">
      <Realm className="org.apache.catalina.realm.LockOutRealm">
        <Realm className="org.apache.catalina.realm.UserDatabaseRealm"
               resourceName="UserDatabase"/>
      </Realm>

      <Host name="localhost" appBase="webapps"
            unpackWARs="true" autoDeploy="true">

        <Valve className="org.apache.catalina.valves.AccessLogValve" directory="logs"
               prefix="localhost_access_log" suffix=".txt"
               pattern="%h %l %u %t &quot;%r&quot; %s %b" />

      </Host>
    </Engine>
  </Service>
</Server>
EOF

    log_success "SSL configured for Tomcat on port ${HTTPS_PORT}"
}

################################################################################
# Create service scripts
################################################################################
create_service_scripts() {
    log_info "Creating service scripts..."

    # Start script
    cat > /usr/local/bin/start-tomcat << EOFSCRIPT
#!/bin/bash
export CATALINA_HOME=${TOMCAT_HOME}
export JAVA_HOME=\$(readlink -f /usr/bin/java | sed 's:/bin/java::')
export JAVA_OPTS="-Xms512m -Xmx2g -Djava.security.egd=file:/dev/./urandom"

# IMPORTANT: Kill any standalone ORDS process before starting Tomcat
# They use the same ports (8080, 9443) and will conflict
if pgrep -f "ords.*serve" > /dev/null 2>&1; then
    echo "Stopping standalone ORDS first (port conflict)..."
    pkill -9 -f "ords.*serve" 2>/dev/null || true
    pkill -9 -f "java.*ords" 2>/dev/null || true
    sleep 3
fi

# Also kill any existing Tomcat to ensure clean restart
if pgrep -f "org.apache.catalina.startup.Bootstrap" > /dev/null 2>&1; then
    echo "Stopping existing Tomcat..."
    \${CATALINA_HOME}/bin/shutdown.sh 2>/dev/null || true
    sleep 2
    pkill -9 -f "org.apache.catalina.startup.Bootstrap" 2>/dev/null || true
    sleep 2
fi

echo "Starting Tomcat..."
echo "  CATALINA_HOME: \$CATALINA_HOME"
echo "  JAVA_HOME: \$JAVA_HOME"

\${CATALINA_HOME}/bin/startup.sh

echo ""
echo "Tomcat starting..."
echo "  HTTP:  http://localhost:${HTTP_PORT}/ords"
echo "  HTTPS: https://localhost:${HTTPS_PORT}/ords"
echo ""
echo "Check logs: tail -f \${CATALINA_HOME}/logs/catalina.out"
EOFSCRIPT
    chmod +x /usr/local/bin/start-tomcat

    # Stop script
    cat > /usr/local/bin/stop-tomcat << EOFSCRIPT
#!/bin/bash
export CATALINA_HOME=${TOMCAT_HOME}
\${CATALINA_HOME}/bin/shutdown.sh
echo "Tomcat stopped"
EOFSCRIPT
    chmod +x /usr/local/bin/stop-tomcat

    # Restart script
    cat > /usr/local/bin/restart-tomcat << EOFSCRIPT
#!/bin/bash
stop-tomcat
sleep 3
start-tomcat
EOFSCRIPT
    chmod +x /usr/local/bin/restart-tomcat

    # Status script
    cat > /usr/local/bin/tomcat-status << EOFSCRIPT
#!/bin/bash
# Check for Tomcat Bootstrap class (this is what Tomcat runs)
if pgrep -f "org.apache.catalina.startup.Bootstrap" > /dev/null; then
    echo "Tomcat is running (via Catalina Bootstrap)"
    pgrep -f "org.apache.catalina.startup.Bootstrap" -a
# Also check for standalone ORDS (in case user is confused)
elif pgrep -f "ords.*serve" > /dev/null; then
    echo "WARNING: ORDS is running in standalone mode, NOT via Tomcat"
    echo "To switch to Tomcat: stop-ords && start-tomcat"
    pgrep -f "ords.*serve" -a
else
    echo "Tomcat is not running"
    echo "To start Tomcat: start-tomcat"
fi
EOFSCRIPT
    chmod +x /usr/local/bin/tomcat-status

    log_success "Service scripts created: start-tomcat, stop-tomcat, restart-tomcat, tomcat-status"
}

################################################################################
# Verify installation
################################################################################
verify_installation() {
    log_info "Verifying installation..."

    # Check Tomcat home
    if [ ! -d "${TOMCAT_HOME}" ]; then
        log_error "Tomcat home directory not found"
        return 1
    fi

    # Check startup script
    if [ ! -x "${TOMCAT_HOME}/bin/startup.sh" ]; then
        log_error "Tomcat startup script not found or not executable"
        return 1
    fi

    # Check ORDS deployment
    if [ ! -f "${TOMCAT_HOME}/webapps/ords.war" ]; then
        log_error "ORDS.war not found in webapps"
        return 1
    fi

    # Check SSL keystore
    if [ -f "${TOMCAT_HOME}/conf/keystore.p12" ]; then
        log_success "SSL keystore found"
    else
        log_warn "SSL keystore not found - HTTPS may not work"
    fi

    log_success "Tomcat installation verified"
    return 0
}

################################################################################
# Main
################################################################################
main() {
    case "$1" in
        --install-only)
            check_prerequisites || exit 1
            install_tomcat
            ;;
        --configure-only)
            configure_tomcat
            configure_tomcat_ssl
            create_service_scripts
            ;;
        --deploy-only)
            deploy_ords_war
            ;;
        --verify)
            verify_installation
            ;;
        --start)
            start-tomcat
            ;;
        --stop)
            stop-tomcat
            ;;
        *)
            # Full installation
            check_prerequisites || exit 1
            install_tomcat
            configure_tomcat
            deploy_ords_war
            configure_tomcat_ssl || log_warn "SSL configuration skipped - run setup-ssl first"
            create_service_scripts
            verify_installation

            echo ""
            echo "=============================================="
            echo " Tomcat Setup Complete!"
            echo "=============================================="
            echo ""
            echo "To start Tomcat:"
            echo "  start-tomcat"
            echo ""
            echo "To stop Tomcat:"
            echo "  stop-tomcat"
            echo ""
            echo "ORDS will be available at:"
            echo "  HTTP:  http://localhost:${HTTP_PORT}/ords"
            echo "  HTTPS: https://localhost:${HTTPS_PORT}/ords"
            echo ""
            echo "Note: Self-signed certificate - accept the browser warning"
            echo ""
            ;;
    esac
}

main "$@"
