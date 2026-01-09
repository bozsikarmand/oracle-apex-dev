#!/bin/bash
# Build System - Argument parser

_ARGS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$_ARGS_DIR/logging.sh"

# Global variables set by parse_args
export COMMAND=""
export PROFILE=""

# Database options
export DB_VERSION=""
export DB_EDITION=""
export DB_SOURCE=""
export DB_IMAGE=""
export DB_SID=""
export DB_SERVICE=""

# Server options
export OL_VERSION=""
export JAVA_VERSION=""
export ORDS_MODE=""
export TOMCAT_VERSION=""

# Runtime options
export RUNTIME=""

# SSL options
export SSL_TYPE=""
export SSL_DOMAIN=""
export SSL_EMAIL=""
export SSL_HOSTNAME=""

# Proxy options
export PROXY_TYPE=""
export PROXY_HTTP_PORT=""
export PROXY_HTTPS_PORT=""
export PROXY_ADMIN_PORT=""

# Secrets options
export SECRETS_PROVIDER=""
export BWS_ACCESS_TOKEN=""
export BWS_PROJECT_ID=""

# MCP options
export MCP_ENABLED=""
export MCP_PORT=""

# Resource limits
export DB_CPU_LIMIT=""
export DB_MEMORY_LIMIT=""
export SERVER_CPU_LIMIT=""
export SERVER_MEMORY_LIMIT=""

# HA options
export ENABLE_DATAGUARD=""
export ENABLE_RMAN=""

# Build options
export NO_CACHE=""
export OFFLINE_MODE=""
export INSTALL_APEX=""
export AUTO_INSTALL_APEX=""

# Kubernetes options
export K8S_NAMESPACE=""
export USE_HELM=""
export HELM_VALUES=""

# Other options
export OUTPUT_DIR=""
export VERBOSE=""
export TIMEZONE=""

print_usage() {
    cat << 'EOF'
Oracle APEX Production-Ready Build System

USAGE:
    ./build.sh [COMMAND] [OPTIONS]

COMMANDS:
    build       Build container images
    deploy      Deploy containers
    config      Generate configuration files
    validate    Validate configuration
    clean       Clean build artifacts
    status      Show deployment status
    logs        View container logs
    help        Show this help message

PROFILE OPTIONS:
    --profile, -p <name>      Use profile (dev|staging|production) [default: dev]

DATABASE OPTIONS:
    --db-version <version>    Database version (19c|21c|23ai|26ai) [default: 26ai]
    --db-edition <edition>    Database edition (free|enterprise|xe) [default: free]
    --db-source <source>      Image source (registry|oracle-github|project-dockerfile) [default: registry]
    --db-image <image>        Custom database image name
    --db-sid <sid>            Oracle SID [default: FREE]
    --db-service <service>    PDB service name [default: FREEPDB1]

SERVER OPTIONS:
    --ol-version <version>    Oracle Linux version (8|9|10) [default: 10]
    --java-version <version>  Java version (17|21) [default: 21]
    --ords-mode <mode>        ORDS deployment mode (standalone|tomcat) [default: tomcat]
    --tomcat-version <ver>    Tomcat version for tomcat mode [default: 9.0.113]
    --runtime <runtime>       Container runtime (docker|podman|kubernetes)

SSL OPTIONS:
    --ssl <type>              SSL type (self-signed|acme|custom-ca) [default: self-signed]
    --ssl-domain <domain>     Domain for SSL certificate (required for ACME)
    --ssl-email <email>       Email for ACME registration (required for ACME)
    --ssl-hostname <host>     Hostname for SSL certificate [default: localhost]

PROXY OPTIONS:
    --proxy <type>            Reverse proxy (traefik|caddy|npm) [default: traefik]
    --proxy-http-port <port>  HTTP port [default: 80]
    --proxy-https-port <port> HTTPS port [default: 443]
    --proxy-admin-port <port> Admin port [default: 8080]

SECRETS OPTIONS:
    --secrets-provider <type> Secret provider (manual|bitwarden|vaultwarden|infisical|env) [default: env]
    --bws-token <token>       Bitwarden Secrets Manager access token
    --bws-project <id>        Bitwarden project ID

MCP OPTIONS:
    --mcp-enabled <bool>      Enable MCP server (true|false) [default: true]
    --mcp-port <port>         MCP server port [default: 3001]

RESOURCE LIMITS:
    --db-cpu <cores>          Database CPU limit [default: 2]
    --db-memory <size>        Database memory limit [default: 4g]
    --server-cpu <cores>      Server CPU limit [default: 3.0]
    --server-memory <size>    Server memory limit [default: 4g]

HIGH AVAILABILITY OPTIONS:
    --enable-dataguard        Enable Oracle Data Guard (Enterprise Edition only)
    --enable-rman             Enable RMAN backup configuration

BUILD OPTIONS:
    --no-cache                Build without using cache
    --offline                 Use offline/local sources
    --install-apex <bool>     Install APEX during build (true|false) [default: true]
    --auto-install <bool>     Auto-install APEX on startup (true|false) [default: true]

KUBERNETES OPTIONS:
    --namespace <ns>          Kubernetes namespace [default: oracle-apex]
    --helm                    Deploy using Helm
    --values <file>           Helm values file path

OTHER OPTIONS:
    --timezone <tz>           Timezone [default: Europe/Budapest]
    --output, -o <dir>        Output directory for generated files
    --verbose, -v             Enable verbose output
    --help, -h                Show this help message

EXAMPLES:
    # Quick development build
    ./build.sh build --profile dev

    # Production build with 23ai Enterprise
    ./build.sh build --profile production \
        --db-version 23ai \
        --db-edition enterprise \
        --ssl acme \
        --ssl-domain apex.example.com \
        --ssl-email admin@example.com \
        --enable-dataguard \
        --enable-rman

    # Build for Oracle Linux 10 with 26ai and Tomcat
    ./build.sh build --ol-version 10 --db-version 26ai --ords-mode tomcat

    # Deploy with Caddy proxy
    ./build.sh deploy --proxy caddy

    # Deploy with Nginx Proxy Manager
    ./build.sh deploy --proxy npm

    # Deploy with custom resource limits
    ./build.sh deploy --db-cpu 4 --db-memory 8g --server-cpu 2 --server-memory 4g

    # Deploy with Bitwarden secrets
    ./build.sh deploy --secrets-provider bitwarden --bws-token <token> --bws-project <id>

    # Offline build with local sources
    ./build.sh build --offline --no-cache

    # Deploy to Kubernetes with Helm
    ./build.sh deploy --runtime kubernetes \
        --helm --values deploy/helm/values-production.yaml

    # Generate configuration only
    ./build.sh config --profile staging --output ./my-config/

    # Validate configuration
    ./build.sh validate --profile production

PROFILES:
    dev         Development defaults (free edition, self-signed SSL, minimal resources)
    staging     Staging defaults (enterprise features enabled, test configuration)
    production  Production defaults (full HA, ACME SSL, CIS hardening enabled)

VERSION COMPATIBILITY:
    Database    Oracle Linux    Java
    --------    ------------    ----
    19c         7, 8            17
    21c         7, 8            17
    23ai        8, 9            17
    26ai        8, 9, 10        17/21

SECRET PROVIDERS:
    manual      Interactive password prompts during installation
    bitwarden   Bitwarden Secrets Manager (cloud)
    vaultwarden Self-hosted Bitwarden (Vaultwarden)
    infisical   Infisical secrets manager
    env         Environment variables from .env file (default)

EOF
}

parse_args() {
    # Default command is help if no args
    if [ $# -eq 0 ]; then
        print_usage
        exit 0
    fi

    # First argument is the command
    COMMAND="$1"
    shift

    # Handle help command
    if [ "$COMMAND" = "help" ] || [ "$COMMAND" = "--help" ] || [ "$COMMAND" = "-h" ]; then
        print_usage
        exit 0
    fi

    # Parse options
    while [ $# -gt 0 ]; do
        case "$1" in
            # Profile
            --profile|-p)
                PROFILE="$2"
                shift 2
                ;;

            # Database options
            --db-version)
                DB_VERSION="$2"
                shift 2
                ;;
            --db-edition)
                DB_EDITION="$2"
                shift 2
                ;;
            --db-source)
                DB_SOURCE="$2"
                shift 2
                ;;
            --db-image)
                DB_IMAGE="$2"
                shift 2
                ;;
            --db-sid)
                DB_SID="$2"
                shift 2
                ;;
            --db-service)
                DB_SERVICE="$2"
                shift 2
                ;;

            # Server options
            --ol-version)
                OL_VERSION="$2"
                shift 2
                ;;
            --java-version)
                JAVA_VERSION="$2"
                shift 2
                ;;
            --ords-mode)
                ORDS_MODE="$2"
                shift 2
                ;;
            --tomcat-version)
                TOMCAT_VERSION="$2"
                shift 2
                ;;
            --runtime)
                RUNTIME="$2"
                shift 2
                ;;

            # SSL options
            --ssl)
                SSL_TYPE="$2"
                shift 2
                ;;
            --ssl-domain)
                SSL_DOMAIN="$2"
                shift 2
                ;;
            --ssl-email)
                SSL_EMAIL="$2"
                shift 2
                ;;
            --ssl-hostname)
                SSL_HOSTNAME="$2"
                shift 2
                ;;

            # Proxy options
            --proxy)
                PROXY_TYPE="$2"
                shift 2
                ;;
            --proxy-http-port)
                PROXY_HTTP_PORT="$2"
                shift 2
                ;;
            --proxy-https-port)
                PROXY_HTTPS_PORT="$2"
                shift 2
                ;;
            --proxy-admin-port)
                PROXY_ADMIN_PORT="$2"
                shift 2
                ;;

            # Secrets options
            --secrets-provider)
                SECRETS_PROVIDER="$2"
                shift 2
                ;;
            --bws-token)
                BWS_ACCESS_TOKEN="$2"
                shift 2
                ;;
            --bws-project)
                BWS_PROJECT_ID="$2"
                shift 2
                ;;

            # MCP options
            --mcp-enabled)
                MCP_ENABLED="$2"
                shift 2
                ;;
            --mcp-port)
                MCP_PORT="$2"
                shift 2
                ;;

            # Resource limits
            --db-cpu)
                DB_CPU_LIMIT="$2"
                shift 2
                ;;
            --db-memory)
                DB_MEMORY_LIMIT="$2"
                shift 2
                ;;
            --server-cpu)
                SERVER_CPU_LIMIT="$2"
                shift 2
                ;;
            --server-memory)
                SERVER_MEMORY_LIMIT="$2"
                shift 2
                ;;

            # HA options
            --enable-dataguard)
                ENABLE_DATAGUARD="true"
                shift
                ;;
            --enable-rman)
                ENABLE_RMAN="true"
                shift
                ;;

            # Build options
            --no-cache)
                NO_CACHE="true"
                shift
                ;;
            --offline)
                OFFLINE_MODE="true"
                shift
                ;;
            --install-apex)
                INSTALL_APEX="$2"
                shift 2
                ;;
            --auto-install)
                AUTO_INSTALL_APEX="$2"
                shift 2
                ;;

            # Kubernetes options
            --namespace)
                K8S_NAMESPACE="$2"
                shift 2
                ;;
            --helm)
                USE_HELM="true"
                shift
                ;;
            --values)
                HELM_VALUES="$2"
                shift 2
                ;;

            # Other options
            --timezone)
                TIMEZONE="$2"
                shift 2
                ;;
            --output|-o)
                OUTPUT_DIR="$2"
                shift 2
                ;;
            --verbose|-v)
                VERBOSE="true"
                shift
                ;;
            --help|-h)
                print_usage
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done

    # Set default profile if not specified
    : "${PROFILE:=dev}"

    # Set default proxy type if not specified
    : "${PROXY_TYPE:=traefik}"

    # Auto-detect Java version for OL10
    if [ "$OL_VERSION" = "10" ] && [ -z "$JAVA_VERSION" ]; then
        JAVA_VERSION="21"
    fi
}
