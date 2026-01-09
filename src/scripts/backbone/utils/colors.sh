#!/bin/bash

#########################################################################
#                                                                       #
#                    Shared Color Definitions                          #
#                       BAW Utils                              #
#                                                                       #
#########################################################################

# Auto-detect: colors only for terminal (TTY), not for files/pipes
# Manual override: NO_COLOR=1 to force disable, FORCE_COLOR=1 to force enable
if [ -n "$NO_COLOR" ]; then
    _use_colors=false
elif [ -n "$FORCE_COLOR" ]; then
    _use_colors=true
elif [ -t 1 ]; then
    # stdout is a terminal
    _use_colors=true
else
    # stdout is redirected to file/pipe
    _use_colors=false
fi

if [ "$_use_colors" = true ]; then
    # Standard color definitions for consistent terminal output
    export RED='\033[0;91m'        # Bright Red - Errors
    export GREEN='\033[0;92m'      # Bright Green - Success
    export YELLOW='\033[1;33m'     # Bright Yellow - Warnings/Labels
    export BLUE='\033[0;34m'       # Blue - Info
    export PURPLE='\033[0;35m'     # Purple - Titles
    export CYAN='\033[1;36m'       # Bright Cyan - Highlights
    export WHITE='\033[1;97m'      # Bright White - Values
    export NC='\033[0m'            # No Color - Reset
else
    export RED=''
    export GREEN=''
    export YELLOW=''
    export BLUE=''
    export PURPLE=''
    export CYAN=''
    export WHITE=''
    export NC=''
fi

unset _use_colors

# Usage in scripts:
# source "$(dirname "$0")/../utils/colors.sh"
# echo -e "${GREEN}Success!${NC}"
