#!/bin/bash

#########################################################################
#                                                                       #
#                    Shared Banner Function                             #
#                         BAW Utils                                     #
#                                                                       #
#########################################################################

# Source colors if not already loaded
if [ -z "$RED" ]; then
    _BANNER_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$_BANNER_SCRIPT_DIR/colors.sh"
fi

# Function to print BAW banner
# Usage: print_baw_banner "Your Title Here"
print_baw_banner() {
    local title="${1:-Banner}"

    # Only clear if running interactively (not in container startup)
    if [ -t 1 ] && [ -n "$TERM" ] && [ "$TERM" != "dumb" ]; then
        clear 2>/dev/null || true
    fi
    echo ""
    echo -e "\e[0;36m ____    ___  __      __\e[0m"
    echo -e "\e[0;36m| __ )  / _ \\ \\ \\    / /\e[0m"
    echo -e "\e[0;36m|  _ \\ | |_| | \\ \\/\\/ /\e[0m"
    echo -e "\e[0;36m| |_) ||  _  |  \\    /\e[0m"
    echo -e "\e[0;36m|____/ |_| |_|   \\/\\/\e[0m"
    echo ""
    echo -e "\e[0;36m-----------------------------------------------------\e[0m"
    echo -e "\e[1m************* ${title} ************* \e[0m"
    echo ""
}

# Usage in scripts:
# source "$(dirname "$0")/../utils/banner.sh"
# print_baw_banner "Database Connection"
