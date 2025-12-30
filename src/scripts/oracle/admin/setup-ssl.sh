#!/bin/bash
################################################################################
# SSL Certificate Setup Script
# Creates self-signed certificates for ORDS HTTPS
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

# Configuration
SSL_DIR="/opt/oracle/ssl"
CERT_DAYS=365
HOSTNAME="${BAW_SSL_HOSTNAME:-localhost}"
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"

echo ""
echo "=============================================="
echo " SSL Certificate Setup for ORDS"
echo "=============================================="
echo ""

# Create SSL directory
log_info "Creating SSL directory..."
mkdir -p ${SSL_DIR}

# Generate private key and self-signed certificate
log_info "Generating self-signed certificate for: ${HOSTNAME}"

openssl req -x509 -nodes -days ${CERT_DAYS} \
    -newkey rsa:2048 \
    -keyout ${SSL_DIR}/server.key \
    -out ${SSL_DIR}/server.crt \
    -subj "/C=HU/ST=Budapest/L=Budapest/O=Development/OU=APEX/CN=${HOSTNAME}" \
    -addext "subjectAltName=DNS:${HOSTNAME},DNS:localhost,DNS:apex-server,IP:127.0.0.1"

# Set permissions
chmod 600 ${SSL_DIR}/server.key
chmod 644 ${SSL_DIR}/server.crt

log_success "Certificate created: ${SSL_DIR}/server.crt"
log_success "Private key created: ${SSL_DIR}/server.key"

# Create PKCS12 keystore for Java/ORDS
log_info "Creating PKCS12 keystore for ORDS..."

openssl pkcs12 -export \
    -in ${SSL_DIR}/server.crt \
    -inkey ${SSL_DIR}/server.key \
    -out ${SSL_DIR}/keystore.p12 \
    -name ords \
    -passout pass:changeit

chmod 600 ${SSL_DIR}/keystore.p12
log_success "Keystore created: ${SSL_DIR}/keystore.p12"

# Update ORDS configuration for HTTPS
log_info "Configuring ORDS for HTTPS..."

ORDS_CONFIG="/opt/oracle/ords-config"

# Ensure global settings directory exists
mkdir -p ${ORDS_CONFIG}/global

# Update or create standalone settings
cat > ${ORDS_CONFIG}/global/standalone.properties << EOF
# ORDS Standalone Settings with SSL
jetty.secure.port=${HTTPS_PORT}
ssl.cert=${SSL_DIR}/server.crt
ssl.cert.key=${SSL_DIR}/server.key
ssl.host=${HOSTNAME}
standalone.https.port=${HTTPS_PORT}
standalone.https.host=0.0.0.0
standalone.doc.root=/tmp/i
standalone.static.context.path=/i
EOF

# Create or update global settings with landing page redirect
log_info "Configuring landing page redirect to APEX..."
cat > ${ORDS_CONFIG}/global/settings.xml << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE properties SYSTEM "http://java.sun.com/dtd/properties.dtd">
<properties>
<comment>Global ORDS Settings</comment>
<entry key="database.api.enabled">true</entry>
<entry key="feature.sdw">true</entry>
<entry key="restEnabledSql.active">true</entry>
<entry key="jdbc.statementTimeout">900</entry>
<entry key="misc.defaultPage">/apex</entry>
</properties>
EOF
log_success "Landing page will redirect to /ords/apex"

log_success "ORDS SSL configuration updated"

# Create ORDS start script (HTTPS only)
log_info "Creating ORDS start script..."

cat > /usr/local/bin/start-ords << 'EOFSCRIPT'
#!/bin/bash
ORDS_BIN="/opt/oracle/ords/bin/ords"
ORDS_CONFIG="/opt/oracle/ords-config"
APEX_IMAGES="/tmp/i"
ORDS_LOG="/tmp/ords.log"
SSL_DIR="/opt/oracle/ssl"
HTTPS_PORT="${BAW_HTTPS_PORT:-9443}"

if [ ! -f "${ORDS_BIN}" ]; then
    echo "ERROR: ORDS not found"
    exit 1
fi

if [ ! -f "${SSL_DIR}/server.crt" ]; then
    echo "ERROR: SSL certificate not found"
    exit 1
fi

echo "Starting ORDS on HTTPS port ${HTTPS_PORT}..."

# Kill only java ords processes, not scripts
pkill -9 -f "java.*ords" 2>/dev/null || true
sleep 3

if [ ! -d "${APEX_IMAGES}" ] || [ -z "$(ls -A ${APEX_IMAGES} 2>/dev/null)" ]; then
    cp -r /opt/oracle/apex/images ${APEX_IMAGES}
fi

export _JAVA_OPTIONS="-Xms512m -Xmx1536m -XX:+UseG1GC"
cd "${ORDS_CONFIG}"
nohup ${ORDS_BIN} --config "${ORDS_CONFIG}" serve \
    --apex-images "${APEX_IMAGES}" \
    --secure \
    --port ${HTTPS_PORT} \
    --certificate ${SSL_DIR}/server.crt \
    --key ${SSL_DIR}/server.key \
    > "${ORDS_LOG}" 2>&1 &

ORDS_PID=$!
echo "ORDS started with PID: ${ORDS_PID}"

for i in {1..45}; do
    if grep -q "Oracle REST Data Services initialized" "${ORDS_LOG}" 2>/dev/null; then
        echo ""
        echo "ORDS Started Successfully!"
        echo "Access: https://localhost:${HTTPS_PORT}/ords/apex"
        exit 0
    fi
    if ! kill -0 $ORDS_PID 2>/dev/null; then
        echo "ERROR: ORDS process died"
        tail -20 "${ORDS_LOG}"
        exit 1
    fi
    sleep 1
done

echo "Timeout. Check: tail -f ${ORDS_LOG}"
exit 1
EOFSCRIPT

chmod +x /usr/local/bin/start-ords

log_success "ORDS start script created"

echo ""
echo "=============================================="
echo " SSL Setup Complete!"
echo "=============================================="
echo ""
echo "Management commands:"
echo "  start-ords  - Start ORDS (HTTPS)"
echo "  stop-ords   - Stop ORDS"
echo ""
echo "HTTPS will be available at:"
echo "  https://localhost:${HTTPS_PORT}/ords/apex"
echo ""
echo "Note: Self-signed certificate - accept the browser warning"
echo ""
