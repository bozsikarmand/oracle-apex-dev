#!/bin/bash
################################################################################
# Build Oracle Database Image from Official Oracle GitHub Dockerfiles
#
# This script clones the official Oracle docker-images repository and builds
# the database image using Oracle's own build scripts.
#
# Benefits:
# - Full transparency - you can inspect every line of the Dockerfile
# - Corporate compliance - build from auditable source
# - Customization - modify build process if needed
#
# Source: https://github.com/oracle/docker-images
################################################################################

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/../../.." && pwd)"

# Source utilities
if [ -f "$SCRIPT_DIR/../backbone/utils/colors.sh" ]; then
    source "$SCRIPT_DIR/../backbone/utils/colors.sh"
fi

# Configuration
ORACLE_DOCKER_IMAGES_REPO="https://github.com/oracle/docker-images.git"
ORACLE_DOCKER_IMAGES_DIR="${PROJECT_DIR}/.oracle-docker-images"
DB_DOCKERFILES_DIR="${ORACLE_DOCKER_IMAGES_DIR}/OracleDatabase/SingleInstance/dockerfiles"

# Version mapping: our version -> Oracle's directory version
declare -A VERSION_MAP=(
    ["26ai"]="23.26.0"
    ["23ai"]="21.3.0"  # Note: 23ai free uses different structure
    ["21c"]="21.3.0"
    ["19c"]="19.3.0"
)

# Edition mapping
declare -A EDITION_MAP=(
    ["26ai"]="free"
    ["23ai"]="free"
    ["21c"]="xe"
    ["19c"]="ee"
)

print_header() {
    echo ""
    echo -e "${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BOLD}║     Build Oracle Database from Official GitHub Dockerfiles       ║${NC}"
    echo -e "${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

show_help() {
    echo "Usage: $0 [OPTIONS]"
    echo ""
    echo "Build Oracle Database container image from official Oracle GitHub sources."
    echo ""
    echo "Options:"
    echo "  --version VERSION    Database version: 26ai, 23ai, 21c, 19c (default: 26ai)"
    echo "  --edition EDITION    Edition: free, xe, ee, se2 (default: based on version)"
    echo "  --tag TAG            Image tag (default: oracle-db-official:<version>)"
    echo "  --no-cache           Build without using cache"
    echo "  --clean              Remove cloned repo and rebuild"
    echo "  --help               Show this help"
    echo ""
    echo "Examples:"
    echo "  $0                           # Build Oracle 26ai Free"
    echo "  $0 --version 21c             # Build Oracle 21c XE"
    echo "  $0 --version 19c --edition ee  # Build Oracle 19c Enterprise"
    echo ""
}

clone_or_update_repo() {
    echo -e "${CYAN}⏳${NC} Checking Oracle docker-images repository..."

    if [ -d "$ORACLE_DOCKER_IMAGES_DIR/.git" ]; then
        echo "  Repository exists, updating..."
        cd "$ORACLE_DOCKER_IMAGES_DIR"
        git fetch origin
        git reset --hard origin/main
        cd "$PROJECT_DIR"
    else
        echo "  Cloning repository..."
        git clone --depth 1 "$ORACLE_DOCKER_IMAGES_REPO" "$ORACLE_DOCKER_IMAGES_DIR"
    fi

    echo -e "${GREEN}✓${NC} Repository ready"
}

check_prerequisites() {
    echo -e "${CYAN}⏳${NC} Checking prerequisites..."

    # Check for container runtime
    if command -v podman &>/dev/null; then
        CONTAINER_RUNTIME="podman"
    elif command -v docker &>/dev/null; then
        CONTAINER_RUNTIME="docker"
    else
        echo -e "${RED}✗${NC} Neither podman nor docker found. Please install one."
        exit 1
    fi
    echo "  Container runtime: $CONTAINER_RUNTIME"

    # Check for git
    if ! command -v git &>/dev/null; then
        echo -e "${RED}✗${NC} git not found. Please install git."
        exit 1
    fi
    echo "  git: $(git --version)"

    echo -e "${GREEN}✓${NC} Prerequisites OK"
}

get_oracle_version_dir() {
    local version="$1"
    echo "${VERSION_MAP[$version]:-$version}"
}

get_oracle_edition() {
    local version="$1"
    local edition="$2"

    if [ -n "$edition" ]; then
        echo "$edition"
    else
        echo "${EDITION_MAP[$version]:-free}"
    fi
}

build_image() {
    local version="$1"
    local edition="$2"
    local tag="$3"
    local no_cache="$4"

    local oracle_version_dir
    oracle_version_dir=$(get_oracle_version_dir "$version")
    edition=$(get_oracle_edition "$version" "$edition")

    local dockerfile_dir="${DB_DOCKERFILES_DIR}/${oracle_version_dir}"

    echo ""
    echo -e "${CYAN}⏳${NC} Building Oracle Database image..."
    echo "  Version: $version (Oracle dir: $oracle_version_dir)"
    echo "  Edition: $edition"
    echo "  Tag: $tag"
    echo "  Source: $dockerfile_dir"
    echo ""

    # Check if directory exists
    if [ ! -d "$dockerfile_dir" ]; then
        echo -e "${RED}✗${NC} Dockerfile directory not found: $dockerfile_dir"
        echo ""
        echo "Available versions:"
        ls -1 "$DB_DOCKERFILES_DIR" 2>/dev/null | grep -E '^[0-9]' | while read -r v; do
            echo "  - $v"
        done
        exit 1
    fi

    # Determine Containerfile/Dockerfile name
    local containerfile=""
    if [ -f "${dockerfile_dir}/Containerfile.${edition}" ]; then
        containerfile="Containerfile.${edition}"
    elif [ -f "${dockerfile_dir}/Dockerfile.${edition}" ]; then
        containerfile="Dockerfile.${edition}"
    elif [ -f "${dockerfile_dir}/Dockerfile" ]; then
        containerfile="Dockerfile"
    else
        echo -e "${RED}✗${NC} No Dockerfile found for edition: $edition"
        echo ""
        echo "Available files in $dockerfile_dir:"
        ls -1 "$dockerfile_dir" | grep -E '(Dockerfile|Containerfile)' || echo "  (none)"
        exit 1
    fi

    echo "  Using: $containerfile"
    echo ""

    # Build options
    local build_opts=()
    if [ "$no_cache" = "true" ]; then
        build_opts+=("--no-cache")
    fi

    # Change to dockerfile directory (Oracle's scripts expect this)
    cd "$dockerfile_dir"

    # Check if Oracle provides a build script
    if [ -f "../buildContainerImage.sh" ]; then
        echo -e "${CYAN}⏳${NC} Using Oracle's buildContainerImage.sh..."
        echo ""

        # Build using Oracle's script
        local build_args="-v ${oracle_version_dir}"

        case "$edition" in
            free) build_args="$build_args -f" ;;
            xe) build_args="$build_args -x" ;;
            ee) build_args="$build_args -e" ;;
            se2) build_args="$build_args -s" ;;
        esac

        if [ "$no_cache" = "true" ]; then
            build_args="$build_args -o '--no-cache'"
        fi

        # shellcheck disable=SC2086
        bash ../buildContainerImage.sh $build_args

        # Tag the built image with our tag
        local oracle_built_tag="oracle/database:${oracle_version_dir}-${edition}"
        echo ""
        echo -e "${CYAN}⏳${NC} Tagging image as: $tag"
        $CONTAINER_RUNTIME tag "$oracle_built_tag" "$tag"

    else
        echo -e "${CYAN}⏳${NC} Building with $CONTAINER_RUNTIME..."
        echo ""

        # Direct build
        $CONTAINER_RUNTIME build \
            "${build_opts[@]}" \
            -t "$tag" \
            -f "$containerfile" \
            .
    fi

    cd "$PROJECT_DIR"

    # Note: Oracle GitHub images already have built-in support for encrypted secrets
    # via /opt/oracle/decryptPassword.sh - no wrapper layer needed

    echo ""
    echo -e "${GREEN}✓${NC} Image built successfully: $tag"
}

show_info() {
    local version="$1"
    local edition="$2"

    local oracle_version_dir
    oracle_version_dir=$(get_oracle_version_dir "$version")
    edition=$(get_oracle_edition "$version" "$edition")

    local dockerfile_dir="${DB_DOCKERFILES_DIR}/${oracle_version_dir}"

    echo ""
    echo -e "${BOLD}Source Information:${NC}"
    echo "  Repository: $ORACLE_DOCKER_IMAGES_REPO"
    echo "  Local path: $dockerfile_dir"
    echo ""
    echo -e "${BOLD}Files you can inspect:${NC}"

    if [ -d "$dockerfile_dir" ]; then
        ls -la "$dockerfile_dir" | tail -n +2 | while read -r line; do
            echo "  $line"
        done
    fi

    echo ""
    echo -e "${YELLOW}Tip:${NC} You can inspect the Dockerfile before building:"
    echo "  cat $dockerfile_dir/Containerfile.${edition}"
    echo ""
}

# Parse arguments
VERSION="26ai"
EDITION=""
TAG=""
NO_CACHE="false"
CLEAN="false"
SHOW_INFO="false"

while [[ $# -gt 0 ]]; do
    case $1 in
        --version)
            VERSION="$2"
            shift 2
            ;;
        --edition)
            EDITION="$2"
            shift 2
            ;;
        --tag)
            TAG="$2"
            shift 2
            ;;
        --no-cache)
            NO_CACHE="true"
            shift
            ;;
        --clean)
            CLEAN="true"
            shift
            ;;
        --info)
            SHOW_INFO="true"
            shift
            ;;
        --help|-h)
            show_help
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Set default tag
if [ -z "$TAG" ]; then
    EDITION_SUFFIX=$(get_oracle_edition "$VERSION" "$EDITION")
    TAG="oracle-db-official:${VERSION}-${EDITION_SUFFIX}"
fi

# Main execution
print_header
check_prerequisites

if [ "$CLEAN" = "true" ] && [ -d "$ORACLE_DOCKER_IMAGES_DIR" ]; then
    echo -e "${CYAN}⏳${NC} Removing existing repository..."
    rm -rf "$ORACLE_DOCKER_IMAGES_DIR"
    echo -e "${GREEN}✓${NC} Repository removed"
fi

clone_or_update_repo

if [ "$SHOW_INFO" = "true" ]; then
    show_info "$VERSION" "$EDITION"
    exit 0
fi

build_image "$VERSION" "$EDITION" "$TAG" "$NO_CACHE"

echo ""
echo -e "${GREEN}════════════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}Build Complete!${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════════════════════${NC}"
echo ""
echo "Image: $TAG"
echo ""
echo "To use this image, update your .env file:"
echo "  ENV_DB_IMAGE=$TAG"
echo ""
echo "Or run:"
echo "  $CONTAINER_RUNTIME run -d --name oracle-db $TAG"
echo ""
