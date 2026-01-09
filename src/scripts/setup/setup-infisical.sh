#!/bin/bash
################################################################################
# Infisical CLI Installation
# Downloads and installs the Infisical CLI tool
#
# Documentation:
# - https://infisical.com/docs/cli/overview
# - https://infisical.com/docs/cli/commands/secrets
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
# Banner
################################################################################
echo ""
echo -e "${BOLD}=============================================="
echo -e " Infisical CLI Setup"
echo -e "==============================================${NC}"
echo ""

################################################################################
# Detect OS and architecture
################################################################################
detect_os() {
    local os
    os=$(uname -s | tr '[:upper:]' '[:lower:]')
    case "$os" in
        linux)
            echo "linux"
            ;;
        darwin)
            echo "darwin"
            ;;
        *)
            log_error "Unsupported OS: $os"
            return 1
            ;;
    esac
}

detect_architecture() {
    local arch
    arch=$(uname -m)
    case "$arch" in
        x86_64|amd64)
            echo "amd64"
            ;;
        aarch64|arm64)
            echo "arm64"
            ;;
        *)
            log_error "Unsupported architecture: $arch"
            return 1
            ;;
    esac
}

################################################################################
# Check if already installed
################################################################################
check_existing() {
    if command -v infisical &> /dev/null; then
        local version
        version=$(infisical --version 2>/dev/null || echo "unknown")
        log_warn "Infisical is already installed: $version"
        read -r -p "Reinstall? [y/N]: " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log_info "Installation cancelled"
            exit 0
        fi
    fi
}

################################################################################
# Install using package manager (preferred method)
################################################################################
install_via_package_manager() {
    local os
    os=$(detect_os) || return 1

    case "$os" in
        linux)
            if command -v apt-get &> /dev/null; then
                log_info "Installing via apt..."
                curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.deb.sh' | sudo -E bash
                sudo apt-get update && sudo apt-get install -y infisical
                return 0
            elif command -v dnf &> /dev/null; then
                log_info "Installing via dnf..."
                curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.rpm.sh' | sudo -E bash
                sudo dnf install -y infisical
                return 0
            elif command -v yum &> /dev/null; then
                log_info "Installing via yum..."
                curl -1sLf 'https://dl.cloudsmith.io/public/infisical/infisical-cli/setup.rpm.sh' | sudo -E bash
                sudo yum install -y infisical
                return 0
            fi
            ;;
        darwin)
            if command -v brew &> /dev/null; then
                log_info "Installing via Homebrew..."
                brew install infisical/get-cli/infisical
                return 0
            fi
            ;;
    esac

    return 1
}

################################################################################
# Install via direct download (fallback)
################################################################################
install_via_download() {
    local os
    os=$(detect_os) || return 1
    local arch
    arch=$(detect_architecture) || return 1
    local temp_dir
    temp_dir=$(mktemp -d)

    log_info "Installing via direct download..."
    log_info "OS: $os, Arch: $arch"

    # Get latest version
    local latest_version
    latest_version=$(curl -s https://api.github.com/repos/Infisical/infisical/releases/latest | grep '"tag_name":' | sed -E 's/.*"v([^"]+)".*/\1/')

    if [ -z "$latest_version" ]; then
        log_warn "Could not determine latest version, using 0.28.1"
        latest_version="0.28.1"
    fi

    log_info "Version: $latest_version"

    # Download
    local download_url="https://github.com/Infisical/infisical/releases/download/v${latest_version}/infisical_${latest_version}_${os}_${arch}.tar.gz"
    local tar_file="${temp_dir}/infisical.tar.gz"

    log_info "Downloading from: $download_url"

    if ! curl -L -o "$tar_file" "$download_url" 2>/dev/null; then
        log_error "Failed to download Infisical"
        rm -rf "$temp_dir"
        return 1
    fi

    # Extract
    log_info "Extracting..."
    if ! tar xzf "$tar_file" -C "$temp_dir"; then
        log_error "Failed to extract archive"
        rm -rf "$temp_dir"
        return 1
    fi

    # Find and install binary
    local binary
    binary=$(find "$temp_dir" -name "infisical" -type f | head -1)
    if [ -z "$binary" ]; then
        log_error "infisical binary not found in archive"
        rm -rf "$temp_dir"
        return 1
    fi

    chmod +x "$binary"

    log_info "Installing to /usr/local/bin/infisical..."
    if [ -w /usr/local/bin ]; then
        mv "$binary" /usr/local/bin/infisical
    else
        sudo mv "$binary" /usr/local/bin/infisical
    fi

    # Cleanup
    rm -rf "$temp_dir"

    log_success "Infisical CLI installed"
    return 0
}

################################################################################
# Verify installation
################################################################################
verify_installation() {
    log_info "Verifying installation..."

    if ! command -v infisical &> /dev/null; then
        log_error "infisical not found in PATH"
        return 1
    fi

    local version
    version=$(infisical --version)
    log_success "Installed version: $version"
}

################################################################################
# Show usage instructions
################################################################################
show_usage() {
    echo ""
    echo -e "${BOLD}Setup Instructions${NC}"
    echo ""
    echo "1. Create an Infisical account and project:"
    echo "   - Go to https://app.infisical.com/"
    echo "   - Create a new Project"
    echo "   - Add secrets: oracle_db_password, oracle_apex_admin_password"
    echo ""
    echo "2. Create a Universal Auth token:"
    echo "   - Go to Project Settings > Machine Identities"
    echo "   - Create a new Machine Identity"
    echo "   - Enable Universal Auth"
    echo "   - Copy the Client ID and Client Secret"
    echo ""
    echo "3. Set environment variables:"
    echo ""
    echo -e "   ${CYAN}export INFISICAL_TOKEN='your-token'${NC}"
    echo -e "   ${CYAN}export INFISICAL_PROJECT_ID='your-project-id'${NC}"
    echo -e "   ${CYAN}export INFISICAL_ENVIRONMENT='dev'${NC}"
    echo ""
    echo "4. For self-hosted Infisical, also set:"
    echo ""
    echo -e "   ${CYAN}export INFISICAL_API_URL='https://your-infisical-url'${NC}"
    echo ""
    echo "5. Test the connection:"
    echo ""
    echo -e "   ${CYAN}infisical secrets --token \$INFISICAL_TOKEN --projectId \$INFISICAL_PROJECT_ID --env \$INFISICAL_ENVIRONMENT${NC}"
    echo ""
    echo "6. Create secrets (via CLI or web interface):"
    echo ""
    echo -e "   ${CYAN}infisical secrets set oracle_db_password='YourDbPassword123!' --projectId \$INFISICAL_PROJECT_ID --env dev${NC}"
    echo -e "   ${CYAN}infisical secrets set oracle_apex_admin_password='YourApexPassword123!' --projectId \$INFISICAL_PROJECT_ID --env dev${NC}"
    echo ""
}

################################################################################
# Show quick reference
################################################################################
show_quick_reference() {
    echo ""
    echo -e "${BOLD}Quick Reference${NC}"
    echo ""
    echo "List secrets:"
    echo -e "  ${CYAN}infisical secrets${NC}"
    echo ""
    echo "Get a specific secret:"
    echo -e "  ${CYAN}infisical secrets get oracle_db_password --plain${NC}"
    echo ""
    echo "Set a secret:"
    echo -e "  ${CYAN}infisical secrets set KEY=value${NC}"
    echo ""
    echo "Export as dotenv:"
    echo -e "  ${CYAN}infisical export --format=dotenv${NC}"
    echo ""
    echo "Run command with secrets:"
    echo -e "  ${CYAN}infisical run -- ./my-script.sh${NC}"
    echo ""
    echo "Login interactively:"
    echo -e "  ${CYAN}infisical login${NC}"
    echo ""
    echo "Login to self-hosted:"
    echo -e "  ${CYAN}infisical login --domain https://your-infisical-url${NC}"
    echo ""
}

################################################################################
# Main
################################################################################
main() {
    case "$1" in
        --check)
            if command -v infisical &> /dev/null; then
                infisical --version
                exit 0
            else
                log_error "Infisical is not installed"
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
            echo "  --check      Check if infisical is installed"
            echo "  --usage      Show setup instructions"
            echo "  --help       Show this help"
            echo ""
            echo "Installation Methods:"
            echo "  1. Package manager (apt, dnf, yum, brew) - preferred"
            echo "  2. Direct download - fallback"
            ;;
        *)
            check_existing

            # Try package manager first, fall back to direct download
            if ! install_via_package_manager; then
                log_info "Package manager installation not available, using direct download..."
                install_via_download || exit 1
            fi

            verify_installation || exit 1
            show_usage
            show_quick_reference
            ;;
    esac
}

main "$@"
