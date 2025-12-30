#!/bin/bash
################################################################################
# Stop Oracle APEX/ORDS
################################################################################

echo "🛑 Stopping Oracle APEX..."

# Check if container is running
if ! docker ps | grep -q "baw-server"; then
    echo "❌ Error: baw-server container is not running"
    exit 1
fi

# Stop ORDS
docker exec baw-server stop-ords
