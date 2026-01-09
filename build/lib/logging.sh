#!/bin/bash
# Build System - Logging utilities

_LOGGING_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$_LOGGING_DIR/colors.sh"

log_info() {
    echo -e "${BLUE}[INFO]${NC} $*"
}

log_success() {
    echo -e "${GREEN}[OK]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*" >&2
}

log_step() {
    echo -e "${CYAN}==>${NC} ${BOLD}$*${NC}"
}

log_substep() {
    echo -e "    ${DIM}->$NC $*"
}

log_header() {
    echo ""
    echo -e "${PURPLE}========================================${NC}"
    echo -e "${PURPLE}  $*${NC}"
    echo -e "${PURPLE}========================================${NC}"
    echo ""
}

# Print a divider line
log_divider() {
    echo -e "${DIM}----------------------------------------${NC}"
}
