#!/bin/bash
################################################################################
# Bitwarden Secrets Manager CLI (bws) Installation
# Downloads and installs the bws CLI tool
#
# Documentation:
# - https://bitwarden.com/help/secrets-manager-cli/
# - https://github.com/bitwarden/sdk-sm
################################################################################

set -e

# shellcheck disable=SC2034
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }

################################################################################
# Configuration
################################################################################
BWS_VERSION="${BWS_VERSION:-1.0.0}"
INSTALL_DIR="${BWS_INSTALL_DIR:-/usr/local/bin}"

################################################################################
# Banner
################################################################################
echo ""
echo -e "${BOLD}=============================================="
echo -e " Bitwarden Secrets Manager CLI Setup"
echo -e "==============================================${NC}"
echo ""

################################################################################
# Detect architecture
################################################################################
detect_architecture() {
    local arch
    arch=$(uname -m)

    case "$arch" in
        x86_64|amd64)
            echo "x86_64-unknown-linux-gnu"
            ;;
        aarch64|arm64)
            echo "aarch64-unknown-linux-gnu"
            ;;
        *)
            log_error "Unsupported architecture: $arch"
            log_info "Supported: x86_64 (AMD64), aarch64 (ARM64)"
            return 1
            ;;
    esac
}

################################################################################
# Check if already installed
################################################################################
check_existing() {
    if command -v bws &> /dev/null; then
        local version
        version=$(bws --version 2>/dev/null || echo "unknown")
        log_warn "bws is already installed: $version"
        read -r -p "Reinstall? [y/N]: " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log_info "Installation cancelled"
            exit 0
        fi
    fi
}

################################################################################
# Download and install bws
################################################################################
install_bws() {
    local arch
    arch=$(detect_architecture) || exit 1
    local temp_dir
    temp_dir=$(mktemp -d)
    local zip_file="${temp_dir}/bws.zip"

    log_info "Detected architecture: $arch"

    # Determine download URL
    # New URL format: bws-{arch}-{version}.zip from bitwarden/sdk-sm repo
    local download_url="https://github.com/bitwarden/sdk-sm/releases/download/bws-v${BWS_VERSION}/bws-${arch}-${BWS_VERSION}.zip"

    log_info "Downloading bws CLI..."
    log_info "URL: $download_url"

    if ! curl -L -o "$zip_file" "$download_url" 2>/dev/null; then
        log_error "Failed to download bws"
        rm -rf "$temp_dir"
        return 1
    fi

    # Verify download
    if [ ! -s "$zip_file" ]; then
        log_error "Downloaded file is empty"
        rm -rf "$temp_dir"
        return 1
    fi

    # Extract
    log_info "Extracting..."
    if ! unzip -q "$zip_file" -d "$temp_dir"; then
        log_error "Failed to extract archive"
        rm -rf "$temp_dir"
        return 1
    fi

    # Find bws binary
    local bws_binary
    bws_binary=$(find "$temp_dir" -name "bws" -type f | head -1)
    if [ -z "$bws_binary" ]; then
        log_error "bws binary not found in archive"
        rm -rf "$temp_dir"
        return 1
    fi

    # Install
    log_info "Installing to ${INSTALL_DIR}/bws..."
    chmod +x "$bws_binary"

    if [ -w "$INSTALL_DIR" ]; then
        mv "$bws_binary" "${INSTALL_DIR}/bws"
    else
        sudo mv "$bws_binary" "${INSTALL_DIR}/bws"
    fi

    # Cleanup
    rm -rf "$temp_dir"

    log_success "bws CLI installed successfully"
}

################################################################################
# Verify installation
################################################################################
verify_installation() {
    log_info "Verifying installation..."

    if ! command -v bws &> /dev/null; then
        log_error "bws not found in PATH"
        log_info "You may need to add ${INSTALL_DIR} to your PATH"
        return 1
    fi

    local version
    version=$(bws --version)
    log_success "Installed version: $version"
}

################################################################################
# Show usage instructions
################################################################################
show_usage() {
    echo ""
    echo -e "${BOLD}Setup Instructions${NC}"
    echo ""
    echo "1. Create a Machine Account in Bitwarden Secrets Manager:"
    echo "   - Go to https://vault.bitwarden.com/#/sm/"
    echo "   - Navigate to Machine Accounts"
    echo "   - Create a new Machine Account"
    echo "   - Generate an Access Token"
    echo ""
    echo "2. Create a Project and add secrets:"
    echo "   - Create a Project"
    echo "   - Add secrets: oracle_db_password, oracle_apex_admin_password"
    echo "   - Grant Machine Account access to the Project"
    echo ""
    echo "3. Set environment variables:"
    echo ""
    echo -e "   ${CYAN}export BWS_ACCESS_TOKEN='your-access-token'${NC}"
    echo -e "   ${CYAN}export BWS_PROJECT_ID='your-project-id'${NC}"
    echo ""
    echo "4. For self-hosted Vaultwarden, also set:"
    echo ""
    echo -e "   ${CYAN}export BWS_API_URL='https://your-vaultwarden-url'${NC}"
    echo ""
    echo "5. Test the connection:"
    echo ""
    echo -e "   ${CYAN}bws secret list${NC}"
    echo ""
    echo "6. Create secrets (if not already created):"
    echo ""
    echo -e "   ${CYAN}bws secret create oracle_db_password 'YourDbPassword123!' \$BWS_PROJECT_ID${NC}"
    echo -e "   ${CYAN}bws secret create oracle_apex_admin_password 'YourApexPassword123!' \$BWS_PROJECT_ID${NC}"
    echo ""
}

################################################################################
# Show quick reference
################################################################################
show_quick_reference() {
    echo ""
    echo -e "${BOLD}Quick Reference${NC}"
    echo ""
    echo "List projects:"
    echo -e "  ${CYAN}bws project list${NC}"
    echo ""
    echo "List secrets:"
    echo -e "  ${CYAN}bws secret list${NC}"
    echo ""
    echo "Get a secret:"
    echo -e "  ${CYAN}bws secret get <secret-id> | jq '.value'${NC}"
    echo ""
    echo "Create a secret:"
    echo -e "  ${CYAN}bws secret create <key> <value> <project-id>${NC}"
    echo ""
    echo "Run command with secrets:"
    echo -e "  ${CYAN}bws run -- ./my-script.sh${NC}"
    echo ""
}

################################################################################
# Main
################################################################################
main() {
    case "$1" in
        --check)
            if command -v bws &> /dev/null; then
                bws --version
                exit 0
            else
                log_error "bws is not installed"
                exit 1
            fi
            ;;
        --usage)
            show_usage
            ;;
        --help)
            echo "Usage: $0 [options]"
            echo ""
            echo "Options:"
            echo "  --check      Check if bws is installed"
            echo "  --usage      Show setup instructions"
            echo "  --help       Show this help"
            echo ""
            echo "Environment variables:"
            echo "  BWS_VERSION      Version to install (default: latest)"
            echo "  BWS_INSTALL_DIR  Installation directory (default: /usr/local/bin)"
            ;;
        *)
            check_existing
            install_bws || exit 1
            verify_installation || exit 1
            show_usage
            show_quick_reference
            ;;
    esac
}

main "$@"
