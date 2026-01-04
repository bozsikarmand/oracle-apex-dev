#!/bin/bash
#
# Builder Startup Script - Downloads and installs Oracle components during build
#

set -e

echo "=========================================="
echo "Oracle Components Builder"
echo "=========================================="

# Create directories
mkdir -p /opt/oracle/instantclient
mkdir -p /opt/oracle/sqlcl
mkdir -p /opt/oracle/apex
mkdir -p /opt/oracle/ords

# Determine architecture
ARCH=$(uname -m)
echo "Architecture: $ARCH"

# Download and extract Instant Client FIRST (required by other components)
echo "Downloading Oracle Instant Client..."
if [ "$ARCH" = "x86_64" ]; then
    INSTANTCLIENT_URL="https://download.oracle.com/otn_software/linux/instantclient/2390000/instantclient-basic-linux.x64-23.9.0.25.07.zip"
elif [ "$ARCH" = "aarch64" ]; then
    INSTANTCLIENT_URL="https://download.oracle.com/otn_software/linux/instantclient/2390000/instantclient-basic-linux.arm64-23.9.0.25.07.zip"
else
    echo "Unsupported architecture: $ARCH"
    exit 1
fi

curl -L -o /tmp/instantclient.zip "$INSTANTCLIENT_URL"
unzip -q /tmp/instantclient.zip -d /opt/oracle/
# Move contents to instantclient directory
if ls /opt/oracle/instantclient_*/* 1> /dev/null 2>&1; then
    cp -r /opt/oracle/instantclient_*/* /opt/oracle/instantclient/
    rm -rf /opt/oracle/instantclient_2*
fi
rm -f /tmp/instantclient.zip
echo "Oracle Instant Client installed at /opt/oracle/instantclient"
ls -la /opt/oracle/instantclient/

# Download and extract SQLcl
echo "Downloading SQLcl..."
SQLCL_URL="${SRC_ORACLE_SQLCL:-https://download.oracle.com/otn_software/java/sqldeveloper/sqlcl-latest.zip}"
curl -L -o /tmp/sqlcl.zip "$SQLCL_URL"
unzip -q /tmp/sqlcl.zip -d /opt/oracle/
rm -f /tmp/sqlcl.zip
echo "SQLcl installed"

echo "=========================================="
echo "Build complete"
echo "=========================================="
