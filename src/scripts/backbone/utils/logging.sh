#!/bin/bash

#########################################################################
#                                                                       #
#                    Shared Logging Functions                          #
#                       BAW Utils                              #
#                                                                       #
#########################################################################

# Source colors if not already loaded
if [ -z "$RED" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$SCRIPT_DIR/colors.sh"
fi

# Get current timestamp
get_timestamp() {
    date '+%Y-%m-%d %H:%M:%S'
}

# Strip ANSI color codes from text
strip_colors() {
    sed 's/\x1b\[[0-9;]*m//g'
}

# Write to log file without colors (if LOG_FILE is set)
_write_to_log() {
    if [ -n "$LOG_FILE" ]; then
        echo -e "$1" | strip_colors >> "$LOG_FILE"
    fi
}

# Log success message
log_success() {
    local msg="${GREEN}✓ $(get_timestamp)${NC} $1"
    echo -e "$msg"
    _write_to_log "$msg"
}

# Log error message
log_error() {
    local msg="${RED}✗ $(get_timestamp)${NC} $1"
    echo -e "$msg" >&2
    _write_to_log "$msg"
}

# Log warning message
log_warning() {
    local msg="${YELLOW}⚠ $(get_timestamp)${NC} $1"
    echo -e "$msg"
    _write_to_log "$msg"
}

# Alias for log_warning
log_warn() {
    log_warning "$1"
}

# Log info message
log_info() {
    local msg="${BLUE}ℹ $(get_timestamp)${NC} $1"
    echo -e "$msg"
    _write_to_log "$msg"
}

# Log progress message
log_progress() {
    local msg="${CYAN}⏳ $(get_timestamp)${NC} $1"
    echo -e "$msg"
    _write_to_log "$msg"
}

# Log step message (alias for progress)
log_step() {
    log_progress "$1"
}

# Print section header
log_section() {
    local msg="${PURPLE}=== $1 ===${NC}"
    echo ""
    echo -e "$msg"
    echo ""
    if [ -n "$LOG_FILE" ]; then
        echo "" >> "$LOG_FILE"
        echo -e "$msg" | strip_colors >> "$LOG_FILE"
        echo "" >> "$LOG_FILE"
    fi
}

# Usage in scripts:
# source "$(dirname "$0")/../utils/logging.sh"
# log_success "Operation completed"
# log_error "Something went wrong"
# log_warning "Check configuration"
# log_info "Processing data"
# log_progress "Connecting to database..."
# log_section "Database Connection"
