#!/bin/bash
# Build System - Container Runtime Detection and Adapter

_RUNTIME_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$_RUNTIME_DIR/logging.sh"

# Detect available container runtime
detect_runtime() {
    local force_runtime="${FORCE_RUNTIME:-}"

    if [ -n "$force_runtime" ]; then
        echo "$force_runtime"
        return
    fi

    # Check for flatpak environment (VSCode extension)
    if command -v flatpak-spawn &> /dev/null; then
        if flatpak-spawn --host podman --version &> /dev/null; then
            echo "podman-flatpak"
            return
        elif flatpak-spawn --host docker --version &> /dev/null; then
            echo "docker-flatpak"
            return
        fi
    fi

    # Standard detection
    if command -v podman &> /dev/null; then
        echo "podman"
    elif command -v docker &> /dev/null; then
        echo "docker"
    else
        echo "unknown"
    fi
}

# Get the container command based on runtime
get_container_cmd() {
    local runtime=$(detect_runtime)

    case "$runtime" in
        podman-flatpak)
            echo "flatpak-spawn --host podman"
            ;;
        docker-flatpak)
            echo "flatpak-spawn --host docker"
            ;;
        podman)
            echo "podman"
            ;;
        docker)
            echo "docker"
            ;;
        *)
            log_error "No container runtime found. Please install Docker or Podman."
            exit 1
            ;;
    esac
}

# Get the compose command
get_compose_cmd() {
    local runtime=$(detect_runtime)

    case "$runtime" in
        podman-flatpak)
            echo "flatpak-spawn --host podman-compose"
            ;;
        docker-flatpak)
            echo "flatpak-spawn --host docker compose"
            ;;
        podman)
            if command -v podman-compose &> /dev/null; then
                echo "podman-compose"
            else
                echo "podman compose"
            fi
            ;;
        docker)
            echo "docker compose"
            ;;
        *)
            log_error "No compose command found."
            exit 1
            ;;
    esac
}

# Get secret management command
get_secret_cmd() {
    local runtime=$(detect_runtime)

    case "$runtime" in
        podman-flatpak)
            echo "flatpak-spawn --host podman secret"
            ;;
        docker-flatpak)
            echo "flatpak-spawn --host docker secret"
            ;;
        podman)
            echo "podman secret"
            ;;
        docker)
            echo "docker secret"
            ;;
        *)
            echo ""
            ;;
    esac
}

# Check if Kubernetes is available
is_kubernetes_available() {
    if command -v kubectl &> /dev/null; then
        if kubectl cluster-info &> /dev/null 2>&1; then
            return 0
        fi
    fi
    return 1
}

# Check if Helm is available
is_helm_available() {
    command -v helm &> /dev/null
}

# Print runtime info
print_runtime_info() {
    local runtime=$(detect_runtime)
    log_info "Detected runtime: $runtime"
    log_info "Container command: $(get_container_cmd)"
    log_info "Compose command: $(get_compose_cmd)"

    if is_kubernetes_available; then
        log_info "Kubernetes: Available"
        if is_helm_available; then
            log_info "Helm: Available"
        fi
    fi
}
