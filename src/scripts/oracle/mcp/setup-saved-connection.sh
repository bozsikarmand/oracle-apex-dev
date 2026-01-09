#!/bin/bash
################################################################################
# Setup Saved SQLcl Connection for MCP
# Creates the baw-ai-conn saved connection with credentials
#
# NOTE: With compliant passwords (only safe characters: _ - . # ! + =),
# no URL encoding is needed. See docs/PASSWORD_REQUIREMENTS.md
################################################################################

# Check required environment variables
if [ -z "$BAW_DB_MCP_USER" ] || [ -z "$BAW_DB_PASSWORD" ]; then
    echo "Error: Required environment variables not set"
    echo "Please set: BAW_DB_MCP_USER, BAW_DB_PASSWORD"
    exit 1
fi

if [ -z "$BAW_DB_HOST" ] || [ -z "$BAW_DB_PORT" ] || [ -z "$BAW_DB_SERVICE" ]; then
    echo "Error: Database connection variables not set"
    echo "Please set: BAW_DB_HOST, BAW_DB_PORT, BAW_DB_SERVICE"
    exit 1
fi

echo "Setting up saved SQLcl connection..."

# Remove old connection data if exists
rm -f /root/.sqlcl/connections.json 2>/dev/null

# Create the saved connection using environment variables
# With compliant passwords, no encoding needed
/opt/oracle/sqlcl/bin/sql /nolog <<EOSQL
CONNECT ${BAW_DB_MCP_USER}/${BAW_DB_PASSWORD}@//${BAW_DB_HOST}:${BAW_DB_PORT}/${BAW_DB_SERVICE}
CONN -save baw-ai-conn -savepwd
EXIT
EOSQL

echo "Saved connection 'baw-ai-conn' created successfully"