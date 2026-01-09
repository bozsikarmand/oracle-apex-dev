#!/bin/bash
################################################################################
# Start SQLcl MCP Server with Saved Connection
# Uses the baw-ai-conn saved connection
################################################################################

# Check if SQLcl is available
if ! command -v sql &> /dev/null; then
    echo "Error: SQLcl not found. Please install SQLcl first."
    exit 1
fi

echo "Starting SQLcl MCP Server with saved connection..."
echo "Connection: baw-ai-conn"

# Start SQLcl MCP server
cd /opt/oracle/sqlcl/bin || exit 1

# Export required environment variables
export ORACLE_HOME=/opt/oracle/instantclient
export LD_LIBRARY_PATH=/opt/oracle/instantclient:$LD_LIBRARY_PATH
JAVA_HOME=$(readlink -f /usr/bin/java | sed 's:/bin/java::')
export JAVA_HOME

# Start MCP server with saved connection
./sql -mcp baw-ai-conn
