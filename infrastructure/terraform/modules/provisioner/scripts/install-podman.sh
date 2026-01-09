#!/bin/bash
################################################################################
# Install and configure Podman for Oracle APEX deployment
# Target: AlmaLinux 10 / Rocky Linux 10
################################################################################

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

################################################################################
# Check if Podman is installed
################################################################################
check_podman() {
    if command -v podman &> /dev/null; then
        log_success "Podman already installed: $(podman --version)"
        return 0
    fi
    return 1
}

################################################################################
# Install Podman
################################################################################
install_podman() {
    log_info "Installing Podman..."

    # Install podman and related tools
    sudo dnf install -y \
        podman \
        podman-compose \
        buildah \
        skopeo \
        container-selinux \
        slirp4netns \
        fuse-overlayfs

    log_success "Podman installed successfully"
}

################################################################################
# Configure rootless Podman
################################################################################
configure_rootless() {
    log_info "Configuring rootless Podman..."

    # Ensure subuid/subgid entries exist
    if ! grep -q "^$(whoami):" /etc/subuid 2>/dev/null; then
        sudo usermod --add-subuids 100000-165535 --add-subgids 100000-165535 "$(whoami)"
        log_info "Added subuid/subgid entries for $(whoami)"
    fi

    # Create user's container config directory
    mkdir -p ~/.config/containers

    # Configure storage
    if [ ! -f ~/.config/containers/storage.conf ]; then
        cat > ~/.config/containers/storage.conf << 'EOF'
[storage]
driver = "overlay"
runroot = "/run/user/1000/containers"
graphroot = "/home/${USER}/.local/share/containers/storage"

[storage.options]
mount_program = "/usr/bin/fuse-overlayfs"
EOF
        log_info "Created storage.conf"
    fi

    # Configure registries
    if [ ! -f ~/.config/containers/registries.conf ]; then
        cat > ~/.config/containers/registries.conf << 'EOF'
unqualified-search-registries = ["docker.io", "quay.io", "ghcr.io", "container-registry.oracle.com"]

[[registry]]
location = "docker.io"

[[registry]]
location = "container-registry.oracle.com"
EOF
        log_info "Created registries.conf"
    fi

    # Enable lingering for current user (containers run without login)
    sudo loginctl enable-linger "$(whoami)"
    log_info "Enabled lingering for $(whoami)"

    # Reset podman to pick up new config
    podman system migrate 2>/dev/null || true

    log_success "Rootless Podman configured"
}

################################################################################
# Verify installation
################################################################################
verify_installation() {
    log_info "Verifying Podman installation..."

    # Check podman
    podman --version

    # Check rootless
    podman info --format '{{.Host.Security.Rootless}}' | grep -q "true" && \
        log_success "Rootless mode: enabled" || \
        log_info "Running as root"

    # Test container run
    log_info "Testing container execution..."
    podman run --rm docker.io/library/alpine:latest echo "Container test successful!"

    log_success "Podman installation verified"
}

################################################################################
# Main
################################################################################
main() {
    log_info "=== Podman Installation Script ==="

    if ! check_podman; then
        install_podman
    fi

    configure_rootless
    verify_installation

    log_success "=== Podman setup complete ==="
}

main "$@"
