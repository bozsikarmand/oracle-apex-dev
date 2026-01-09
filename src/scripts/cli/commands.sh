#!/bin/bash
# ============================================
# Commands CLI - Display Available Commands
# ============================================
# Shows list of all available CLI commands
# Usage: commands
# ============================================

# Source the display function
# shellcheck disable=SC1091
source /usr/baw/scripts/backbone/utils/commands.sh

# Execute the display function
display_commands
