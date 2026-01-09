#!/bin/bash
#
# Oracle APEX Production-Ready Build System
#
# Unified CLI for building and deploying Oracle APEX environments
# with support for multiple database versions, Oracle Linux versions,
# and deployment targets (Docker, Podman, Kubernetes).
#
# Usage: ./build.sh [COMMAND] [OPTIONS]
# Run ./build.sh --help for full documentation
#

set -euo pipefail

# Get script location
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Source library modules
source "$SCRIPT_DIR/lib/colors.sh"
source "$SCRIPT_DIR/lib/logging.sh"
source "$SCRIPT_DIR/lib/args.sh"
source "$SCRIPT_DIR/lib/config.sh"
source "$SCRIPT_DIR/lib/runtime.sh"
source "$SCRIPT_DIR/lib/validate.sh"

# Banner
print_banner() {
    echo -e "${CYAN}"
    cat << 'EOF'
   ___                _         _    ____  _______  __
  / _ \ _ __ __ _  ___| | ___   / \  |  _ \| ____\ \/ /
 | | | | '__/ _` |/ __| |/ _ \ / _ \ | |_) |  _|  \  /
 | |_| | | | (_| | (__| |  __// ___ \|  __/| |___ /  \
  \___/|_|  \__,_|\___|_|\___/_/   \_\_|   |_____/_/\_\

  Production-Ready Build System
EOF
    echo -e "${NC}"
}

# Build command
cmd_build() {
    log_header "Building Oracle APEX Environment"

    # Get effective configuration
    local ol="${OL_VERSION:-$DEFAULT_OL_VERSION}"
    local java="${JAVA_VERSION:-$DEFAULT_JAVA_VERSION}"
    local db="${DB_VERSION:-$DEFAULT_DB_VERSION}"
    local edition="${DB_EDITION:-$DEFAULT_DB_EDITION}"
    local ords="${ORDS_MODE:-$DEFAULT_ORDS_MODE}"

    # Auto-set Java 21 for OL10
    if [ "$ol" = "10" ] && [ "$java" = "17" ]; then
        java="21"
        log_info "Auto-selecting Java 21 for Oracle Linux 10"
    fi

    print_config

    # Validate
    if ! validate_all; then
        exit 1
    fi

    # Determine runtime
    local runtime="${RUNTIME:-$(detect_runtime)}"
    local container_cmd=$(get_container_cmd)
    local compose_cmd=$(get_compose_cmd)

    log_step "Using container runtime: $runtime"

    # Build arguments
    local build_args=""
    build_args+=" --build-arg OL_VERSION=$ol"
    build_args+=" --build-arg JAVA_VERSION=$java"
    build_args+=" --build-arg ORDS_DEPLOYMENT_MODE=$ords"
    build_args+=" --build-arg INSTALL_APEX=true"

    if [ -n "$NO_CACHE" ]; then
        build_args+=" --no-cache"
    fi

    # Use parameterized Dockerfile
    local dockerfile="$PROJECT_ROOT/containers/server/Dockerfile"
    if [ -f "$dockerfile" ]; then
        log_step "Building with parameterized Dockerfile"
        $container_cmd build $build_args -f "$dockerfile" -t apex-oracle-server:latest "$PROJECT_ROOT"
    else
        log_error "Dockerfile not found: $dockerfile"
        exit 1
    fi

    log_success "Build completed successfully"

    # Show next steps
    echo ""
    log_info "Next steps:"
    log_substep "./build.sh deploy --profile $PROFILE"
    log_substep "Access APEX at https://localhost:9443/ords/apex"
}

# Deploy command
cmd_deploy() {
    log_header "Deploying Oracle APEX Environment"

    local runtime="${RUNTIME:-$(detect_runtime)}"

    if [ "$runtime" = "kubernetes" ] || [ "$USE_HELM" = "true" ]; then
        cmd_deploy_kubernetes
    else
        cmd_deploy_compose
    fi
}

# Deploy with docker-compose/podman-compose
cmd_deploy_compose() {
    local compose_cmd=$(get_compose_cmd)
    local compose_file="$PROJECT_ROOT/docker-compose.yml"
    local compose_args="-f $compose_file"

    # Check if generated compose file exists in deploy/docker
    if [ -f "$PROJECT_ROOT/deploy/docker/docker-compose.yml" ]; then
        compose_file="$PROJECT_ROOT/deploy/docker/docker-compose.yml"
        compose_args="-f $compose_file"
    fi

    # Handle proxy type overlay
    local proxy="${PROXY_TYPE:-traefik}"
    case "$proxy" in
        traefik)
            # Traefik is default in docker-compose.yml, no overlay needed
            log_substep "Proxy: Traefik (default)"
            ;;
        caddy)
            if [ -f "$PROJECT_ROOT/docker-compose.caddy.yml" ]; then
                compose_args="$compose_args -f $PROJECT_ROOT/docker-compose.caddy.yml"
                log_substep "Proxy: Caddy (overlay)"
            else
                log_warn "Caddy overlay not found, using default Traefik"
            fi
            ;;
        npm)
            if [ -f "$PROJECT_ROOT/docker-compose.npm.yml" ]; then
                compose_args="$compose_args -f $PROJECT_ROOT/docker-compose.npm.yml"
                log_substep "Proxy: Nginx Proxy Manager (overlay)"
            else
                log_warn "NPM overlay not found, using default Traefik"
            fi
            ;;
        *)
            log_warn "Unknown proxy type: $proxy, using default Traefik"
            ;;
    esac

    log_step "Deploying with: $compose_cmd"
    log_substep "Compose file(s): $compose_args"

    # Export ALL environment variables for compose
    # Database
    export ENV_DB_VERSION="${DB_VERSION:-$DEFAULT_DB_VERSION}"
    export ENV_DB_EDITION="${DB_EDITION:-$DEFAULT_DB_EDITION}"
    export ENV_DB_SOURCE="${DB_SOURCE:-$DEFAULT_DB_SOURCE}"
    export ENV_DB_IMAGE="${DB_IMAGE:-}"
    export ENV_DB_SID="${DB_SID:-$DEFAULT_DB_SID}"
    export ENV_DB_SERVICE="${DB_SERVICE:-$DEFAULT_DB_SERVICE}"

    # Server
    export ENV_OL_VERSION="${OL_VERSION:-$DEFAULT_OL_VERSION}"
    export ENV_JAVA_VERSION="${JAVA_VERSION:-$DEFAULT_JAVA_VERSION}"
    export ENV_ORDS_DEPLOYMENT_MODE="${ORDS_MODE:-$DEFAULT_ORDS_MODE}"
    export ENV_TOMCAT_VERSION="${TOMCAT_VERSION:-$DEFAULT_TOMCAT_VERSION}"

    # SSL
    export ENV_SSL_TYPE="${SSL_TYPE:-$DEFAULT_SSL_TYPE}"
    export ENV_SSL_HOSTNAME="${SSL_HOSTNAME:-$DEFAULT_SSL_HOSTNAME}"
    export ENV_SSL_DOMAIN="${SSL_DOMAIN:-}"
    export ENV_SSL_EMAIL="${SSL_EMAIL:-}"

    # Proxy
    export ENV_PROXY_TYPE="$proxy"
    export ENV_PROXY_HTTP_PORT="${PROXY_HTTP_PORT:-$DEFAULT_PROXY_HTTP_PORT}"
    export ENV_PROXY_HTTPS_PORT="${PROXY_HTTPS_PORT:-$DEFAULT_PROXY_HTTPS_PORT}"
    export ENV_PROXY_ADMIN_PORT="${PROXY_ADMIN_PORT:-$DEFAULT_PROXY_ADMIN_PORT}"

    # Secrets
    export ENV_SECRETS_PROVIDER="${SECRETS_PROVIDER:-$DEFAULT_SECRETS_PROVIDER}"
    export ENV_BWS_ACCESS_TOKEN="${BWS_ACCESS_TOKEN:-}"
    export ENV_BWS_PROJECT_ID="${BWS_PROJECT_ID:-}"

    # MCP
    export ENV_MCP_ENABLED="${MCP_ENABLED:-$DEFAULT_MCP_ENABLED}"
    export ENV_MCP_PORT="${MCP_PORT:-$DEFAULT_MCP_PORT}"

    # Resource limits
    export ENV_DB_CPU_LIMIT="${DB_CPU_LIMIT:-$DEFAULT_DB_CPU_LIMIT}"
    export ENV_DB_MEMORY_LIMIT="${DB_MEMORY_LIMIT:-$DEFAULT_DB_MEMORY_LIMIT}"
    export ENV_SERVER_CPU_LIMIT="${SERVER_CPU_LIMIT:-$DEFAULT_SERVER_CPU_LIMIT}"
    export ENV_SERVER_MEMORY_LIMIT="${SERVER_MEMORY_LIMIT:-$DEFAULT_SERVER_MEMORY_LIMIT}"

    # Other
    export ENV_TIME_ZONE="${TIMEZONE:-$DEFAULT_TIMEZONE}"
    export ENV_INSTALL_APEX="${INSTALL_APEX:-true}"
    export ENV_AUTO_INSTALL_APEX_ON_STARTUP="${AUTO_INSTALL_APEX:-true}"
    export ENV_SRC_OFFLINE_MODE="${OFFLINE_MODE:-false}"

    log_substep "ORDS Mode: $ENV_ORDS_DEPLOYMENT_MODE"

    $compose_cmd $compose_args up -d

    log_success "Deployment started"

    # Show proxy-specific access info
    case "$proxy" in
        traefik)
            log_info "Access APEX: https://localhost/ords/apex"
            log_info "Traefik Dashboard: http://localhost:8080/dashboard/"
            ;;
        caddy)
            log_info "Access APEX: https://localhost/ords/apex"
            ;;
        npm)
            log_info "Access APEX: https://localhost/ords/apex (after NPM setup)"
            log_info "NPM Admin: http://localhost:81 (admin@example.com / changeme)"
            ;;
    esac

    log_info "Check status with: ./build.sh status"
}

# Deploy with Kubernetes/Helm
cmd_deploy_kubernetes() {
    if ! is_kubernetes_available; then
        log_error "Kubernetes cluster not available"
        exit 1
    fi

    local namespace="${K8S_NAMESPACE:-oracle-apex}"

    if [ "$USE_HELM" = "true" ]; then
        if ! is_helm_available; then
            log_error "Helm is not installed"
            exit 1
        fi

        local helm_dir="$PROJECT_ROOT/deploy/helm/oracle-apex"
        local values_file="${HELM_VALUES:-$helm_dir/values.yaml}"

        log_step "Deploying with Helm"
        log_substep "Chart: $helm_dir"
        log_substep "Values: $values_file"
        log_substep "Namespace: $namespace"

        helm upgrade --install oracle-apex "$helm_dir" \
            --namespace "$namespace" \
            --create-namespace \
            --values "$values_file"
    else
        log_step "Deploying with kubectl"
        local k8s_dir="$PROJECT_ROOT/deploy/kubernetes/base"

        if [ -d "$k8s_dir" ]; then
            kubectl apply -k "$k8s_dir" -n "$namespace"
        else
            log_error "Kubernetes manifests not found at $k8s_dir"
            exit 1
        fi
    fi

    log_success "Kubernetes deployment initiated"
}

# Generate configuration
cmd_config() {
    log_header "Generating Configuration"

    local output="${OUTPUT_DIR:-$PROJECT_ROOT/deploy/docker}"
    mkdir -p "$output"

    print_config

    log_step "Generating files to: $output"

    # Generate .env file with ALL options
    cat > "$output/.env" << EOF
# Generated by build.sh - Profile: ${PROFILE}
# Generated at: $(date -Iseconds)

#------------------------------------------------------------------------------
# REGIONAL SETTINGS
#------------------------------------------------------------------------------
ENV_TIME_ZONE=${TIMEZONE:-$DEFAULT_TIMEZONE}

#------------------------------------------------------------------------------
# DATABASE CONFIGURATION
#------------------------------------------------------------------------------
ENV_DB_VERSION=${DB_VERSION:-$DEFAULT_DB_VERSION}
ENV_DB_EDITION=${DB_EDITION:-$DEFAULT_DB_EDITION}
ENV_DB_SOURCE=${DB_SOURCE:-$DEFAULT_DB_SOURCE}
ENV_DB_SID=${DB_SID:-$DEFAULT_DB_SID}
ENV_DB_SERVICE=${DB_SERVICE:-$DEFAULT_DB_SERVICE}

#------------------------------------------------------------------------------
# SERVER CONFIGURATION
#------------------------------------------------------------------------------
ENV_OL_VERSION=${OL_VERSION:-$DEFAULT_OL_VERSION}
ENV_JAVA_VERSION=${JAVA_VERSION:-$DEFAULT_JAVA_VERSION}
ENV_ORDS_DEPLOYMENT_MODE=${ORDS_MODE:-$DEFAULT_ORDS_MODE}
ENV_TOMCAT_VERSION=${TOMCAT_VERSION:-$DEFAULT_TOMCAT_VERSION}

#------------------------------------------------------------------------------
# SSL CONFIGURATION
#------------------------------------------------------------------------------
ENV_SSL_TYPE=${SSL_TYPE:-$DEFAULT_SSL_TYPE}
ENV_SSL_HOSTNAME=${SSL_HOSTNAME:-$DEFAULT_SSL_HOSTNAME}
EOF

    [ -n "$SSL_DOMAIN" ] && echo "ENV_SSL_DOMAIN=${SSL_DOMAIN}" >> "$output/.env"
    [ -n "$SSL_EMAIL" ] && echo "ENV_SSL_EMAIL=${SSL_EMAIL}" >> "$output/.env"

    cat >> "$output/.env" << EOF

#------------------------------------------------------------------------------
# PROXY CONFIGURATION
#------------------------------------------------------------------------------
ENV_PROXY_TYPE=${PROXY_TYPE:-$DEFAULT_PROXY_TYPE}
ENV_PROXY_HTTP_PORT=${PROXY_HTTP_PORT:-$DEFAULT_PROXY_HTTP_PORT}
ENV_PROXY_HTTPS_PORT=${PROXY_HTTPS_PORT:-$DEFAULT_PROXY_HTTPS_PORT}
ENV_PROXY_ADMIN_PORT=${PROXY_ADMIN_PORT:-$DEFAULT_PROXY_ADMIN_PORT}

#------------------------------------------------------------------------------
# SECRET MANAGEMENT
#------------------------------------------------------------------------------
ENV_SECRETS_PROVIDER=${SECRETS_PROVIDER:-$DEFAULT_SECRETS_PROVIDER}
EOF

    [ -n "$BWS_ACCESS_TOKEN" ] && echo "ENV_BWS_ACCESS_TOKEN=${BWS_ACCESS_TOKEN}" >> "$output/.env"
    [ -n "$BWS_PROJECT_ID" ] && echo "ENV_BWS_PROJECT_ID=${BWS_PROJECT_ID}" >> "$output/.env"

    cat >> "$output/.env" << EOF

#------------------------------------------------------------------------------
# MCP CONFIGURATION
#------------------------------------------------------------------------------
ENV_MCP_ENABLED=${MCP_ENABLED:-$DEFAULT_MCP_ENABLED}
ENV_MCP_PORT=${MCP_PORT:-$DEFAULT_MCP_PORT}

#------------------------------------------------------------------------------
# RESOURCE LIMITS
#------------------------------------------------------------------------------
ENV_DB_CPU_LIMIT=${DB_CPU_LIMIT:-$DEFAULT_DB_CPU_LIMIT}
ENV_DB_MEMORY_LIMIT=${DB_MEMORY_LIMIT:-$DEFAULT_DB_MEMORY_LIMIT}
ENV_SERVER_CPU_LIMIT=${SERVER_CPU_LIMIT:-$DEFAULT_SERVER_CPU_LIMIT}
ENV_SERVER_MEMORY_LIMIT=${SERVER_MEMORY_LIMIT:-$DEFAULT_SERVER_MEMORY_LIMIT}

#------------------------------------------------------------------------------
# STARTUP BEHAVIOR
#------------------------------------------------------------------------------
ENV_INSTALL_APEX=${INSTALL_APEX:-true}
ENV_AUTO_INSTALL_APEX_ON_STARTUP=${AUTO_INSTALL_APEX:-true}
ENV_SRC_OFFLINE_MODE=${OFFLINE_MODE:-false}
EOF

    # Add HA settings if enabled
    if [ "$ENABLE_DATAGUARD" = "true" ]; then
        echo "" >> "$output/.env"
        echo "#------------------------------------------------------------------------------" >> "$output/.env"
        echo "# HIGH AVAILABILITY" >> "$output/.env"
        echo "#------------------------------------------------------------------------------" >> "$output/.env"
        echo "ENV_ENABLE_DATAGUARD=true" >> "$output/.env"
    fi
    if [ "$ENABLE_RMAN" = "true" ]; then
        [ "$ENABLE_DATAGUARD" != "true" ] && {
            echo "" >> "$output/.env"
            echo "#------------------------------------------------------------------------------" >> "$output/.env"
            echo "# HIGH AVAILABILITY" >> "$output/.env"
            echo "#------------------------------------------------------------------------------" >> "$output/.env"
        }
        echo "ENV_ENABLE_RMAN=true" >> "$output/.env"
    fi

    log_success "Generated: $output/.env"
    log_info "Review and customize the generated files as needed"
}

# Validate configuration
cmd_validate() {
    log_header "Validating Configuration"

    # Load profile if specified
    if [ -n "$PROFILE" ]; then
        load_profile "$PROFILE"
    fi

    print_config

    if validate_all; then
        log_success "All validations passed"
        exit 0
    else
        exit 1
    fi
}

# Show status
cmd_status() {
    log_header "Deployment Status"

    local container_cmd=$(get_container_cmd)

    log_step "Container Status"
    $container_cmd ps -a --filter "name=apex-oracle" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" 2>/dev/null || \
        $container_cmd ps -a --filter "name=apex-oracle"

    echo ""
    log_step "Health Check"
    if curl -sk "https://localhost:9443/ords/" -o /dev/null -w "%{http_code}" 2>/dev/null | grep -q "200\|302"; then
        log_success "APEX/ORDS is responding"
    else
        log_warn "APEX/ORDS may not be ready yet"
    fi
}

# View logs
cmd_logs() {
    local container_cmd=$(get_container_cmd)

    log_step "Container Logs"
    $container_cmd logs -f apex-oracle-server 2>/dev/null || \
        log_error "Container 'apex-oracle-server' not found"
}

# Clean build artifacts
cmd_clean() {
    log_header "Cleaning Build Artifacts"

    local container_cmd=$(get_container_cmd)

    log_step "Stopping containers..."
    $container_cmd stop apex-oracle-server apex-oracle-database 2>/dev/null || true

    log_step "Removing containers..."
    $container_cmd rm apex-oracle-server apex-oracle-database 2>/dev/null || true

    log_step "Removing generated files..."
    rm -f "$PROJECT_ROOT/deploy/docker/.env"
    rm -f "$PROJECT_ROOT/deploy/docker/docker-compose.yml"

    log_success "Cleanup completed"
}

# Main entry point
main() {
    # Parse command line arguments
    parse_args "$@"

    # Show banner (unless help)
    if [ "$COMMAND" != "help" ]; then
        print_banner
    fi

    # Initialize configuration
    init_config

    # Load profile if specified
    if [ -n "$PROFILE" ] && [ "$PROFILE" != "help" ]; then
        load_profile "$PROFILE" || true
    fi

    # Execute command
    case "$COMMAND" in
        build)
            cmd_build
            ;;
        deploy)
            cmd_deploy
            ;;
        config)
            cmd_config
            ;;
        validate)
            cmd_validate
            ;;
        status)
            cmd_status
            ;;
        logs)
            cmd_logs
            ;;
        clean)
            cmd_clean
            ;;
        help|--help|-h)
            print_usage
            ;;
        *)
            log_error "Unknown command: $COMMAND"
            echo "Use './build.sh help' for usage information"
            exit 1
            ;;
    esac
}

# Run main
main "$@"
