#!/bin/bash
################################################################################
# Oracle APEX Proxmox Deployment Script
#
# This script automatically creates a new VM and deploys Oracle APEX.
# Uses workspace isolation to avoid affecting existing VMs.
#
# Usage:
#   ./deploy.sh                    # Interactive mode
#   ./deploy.sh apex-prod          # With specified workspace name
#   ./deploy.sh apex-prod --auto   # Fully automatic (no prompts)
#
# Prerequisites:
#   - opentofu (tofu), sops, age installed
#   - Age key: ~/.config/sops/age/keys.txt
#   - tofu.tfvars.enc encrypted (or tofu.tfvars)
################################################################################

set -euo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# Script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENV_DIR="${SCRIPT_DIR}/environments/production"

# Default values
WORKSPACE_NAME=""
AUTO_APPROVE=false
SKIP_ENCRYPT=false

#------------------------------------------------------------------------------
# Logging
#------------------------------------------------------------------------------
log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[OK]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_step() { echo -e "\n${CYAN}=== $1 ===${NC}\n"; }

#------------------------------------------------------------------------------
# Usage
#------------------------------------------------------------------------------
usage() {
    cat << EOF
Usage: $0 [WORKSPACE_NAME] [OPTIONS]

Automatic Oracle APEX deployment to Proxmox VM.

Arguments:
  WORKSPACE_NAME    OpenTofu workspace name (e.g., apex-prod, apex-test)
                    If not specified, will prompt interactively

Options:
  --auto            Automatic mode (no prompts, tofu auto-approve)
  --skip-encrypt    Don't encrypt state at the end
  --destroy         Delete the specified workspace and VM
  --list            List existing workspaces
  -h, --help        Show this help

Examples:
  $0                          # Interactive deployment
  $0 apex-prod                # Create apex-prod workspace
  $0 apex-prod --auto         # Fully automatic
  $0 apex-prod --destroy      # Delete apex-prod
  $0 --list                   # List workspaces

EOF
    exit 0
}

#------------------------------------------------------------------------------
# Parse arguments
#------------------------------------------------------------------------------
parse_args() {
    local DESTROY=false
    local LIST=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --auto)
                AUTO_APPROVE=true
                shift
                ;;
            --skip-encrypt)
                SKIP_ENCRYPT=true
                shift
                ;;
            --destroy)
                DESTROY=true
                shift
                ;;
            --list)
                LIST=true
                shift
                ;;
            -h|--help)
                usage
                ;;
            -*)
                log_error "Unknown option: $1"
                usage
                ;;
            *)
                if [ -z "$WORKSPACE_NAME" ]; then
                    WORKSPACE_NAME="$1"
                fi
                shift
                ;;
        esac
    done

    # List mode
    if [ "$LIST" = true ]; then
        list_workspaces
        exit 0
    fi

    # Destroy mode
    if [ "$DESTROY" = true ]; then
        if [ -z "$WORKSPACE_NAME" ]; then
            log_error "Workspace name is required for --destroy option"
            exit 1
        fi
        destroy_workspace
        exit 0
    fi
}

#------------------------------------------------------------------------------
# Check prerequisites
#------------------------------------------------------------------------------
check_prerequisites() {
    log_step "Checking prerequisites"

    local MISSING=()

    # OpenTofu
    if ! command -v tofu &> /dev/null; then
        MISSING+=("opentofu")
    else
        log_success "OpenTofu: $(tofu version -json | jq -r '.tofu_version')"
    fi

    # SOPS
    if ! command -v sops &> /dev/null; then
        MISSING+=("sops")
    else
        log_success "SOPS: $(sops --version 2>&1 | head -1)"
    fi

    # Age
    if ! command -v age &> /dev/null; then
        MISSING+=("age")
    else
        log_success "Age: $(age --version)"
    fi

    # Age key
    if [ ! -f ~/.config/sops/age/keys.txt ]; then
        log_error "Age key not found: ~/.config/sops/age/keys.txt"
        log_info "Generate with: age-keygen -o ~/.config/sops/age/keys.txt"
        MISSING+=("age-key")
    else
        log_success "Age key: ~/.config/sops/age/keys.txt"
    fi

    # Configuration
    if [ ! -f "${ENV_DIR}/tofu.tfvars" ] && [ ! -f "${ENV_DIR}/tofu.tfvars.enc" ]; then
        log_error "No configuration found: ${ENV_DIR}/tofu.tfvars[.enc]"
        log_info "Copy: cp tofu.tfvars.example environments/production/tofu.tfvars"
        MISSING+=("config")
    else
        log_success "Configuration: found"
    fi

    if [ ${#MISSING[@]} -gt 0 ]; then
        log_error "Missing prerequisites: ${MISSING[*]}"
        exit 1
    fi

    log_success "All prerequisites satisfied"
}

#------------------------------------------------------------------------------
# Decrypt configuration
#------------------------------------------------------------------------------
decrypt_config() {
    log_step "Decrypting configuration"

    cd "$ENV_DIR"

    # Decrypt tfvars if encrypted
    if [ -f "tofu.tfvars.enc" ] && [ ! -f "tofu.tfvars" ]; then
        log_info "Decrypting tofu.tfvars..."
        sops -d tofu.tfvars.enc > tofu.tfvars
        log_success "Decrypted"
    elif [ -f "tofu.tfvars" ]; then
        log_info "tofu.tfvars already exists (plaintext)"
    fi

    # Decrypt state if encrypted
    if [ -f "tofu.tfstate.enc" ] && [ ! -f "tofu.tfstate" ]; then
        log_info "Decrypting tofu.tfstate..."
        sops -d tofu.tfstate.enc > tofu.tfstate
        log_success "Decrypted"
    fi
}

#------------------------------------------------------------------------------
# Get/validate workspace name
#------------------------------------------------------------------------------
get_workspace_name() {
    log_step "Workspace configuration"

    if [ -z "$WORKSPACE_NAME" ]; then
        # Interactive mode
        echo -e "${CYAN}Enter a unique name for this deployment.${NC}"
        echo -e "${CYAN}This will be the OpenTofu workspace and VM name.${NC}"
        echo ""
        read -rp "Workspace name (e.g., apex-prod, apex-test): " WORKSPACE_NAME

        if [ -z "$WORKSPACE_NAME" ]; then
            WORKSPACE_NAME="apex-$(date +%Y%m%d)"
            log_warn "Empty name, using default: $WORKSPACE_NAME"
        fi
    fi

    # Validation
    if [[ ! "$WORKSPACE_NAME" =~ ^[a-z][a-z0-9-]*$ ]]; then
        log_error "Invalid workspace name: $WORKSPACE_NAME"
        log_info "Only lowercase letters, numbers, and hyphens allowed, starting with a letter"
        exit 1
    fi

    log_success "Workspace: $WORKSPACE_NAME"
}

#------------------------------------------------------------------------------
# OpenTofu initialization and workspace
#------------------------------------------------------------------------------
init_tofu() {
    log_step "OpenTofu initialization"

    cd "$ENV_DIR"

    # Init
    log_info "Running tofu init..."
    tofu init -upgrade -input=false

    # Create/switch workspace
    log_info "Workspace: $WORKSPACE_NAME"

    if tofu workspace list | grep -q "^\*\? *${WORKSPACE_NAME}$"; then
        log_info "Switching to existing workspace: $WORKSPACE_NAME"
        tofu workspace select "$WORKSPACE_NAME"
    else
        log_info "Creating new workspace: $WORKSPACE_NAME"
        tofu workspace new "$WORKSPACE_NAME"
    fi

    log_success "Active workspace: $(tofu workspace show)"
}

#------------------------------------------------------------------------------
# OpenTofu plan
#------------------------------------------------------------------------------
run_plan() {
    log_step "OpenTofu Plan"

    cd "$ENV_DIR"

    # VM hostname override with workspace name
    log_info "VM hostname: $WORKSPACE_NAME"

    tofu plan \
        -var="vm_hostname=${WORKSPACE_NAME}" \
        -out=tfplan \
        -input=false

    log_success "Plan complete"

    # Ask for confirmation in non-auto mode
    if [ "$AUTO_APPROVE" = false ]; then
        echo ""
        read -rp "Continue with deployment? [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log_warn "Deployment cancelled"
            rm -f tfplan
            exit 0
        fi
    fi
}

#------------------------------------------------------------------------------
# OpenTofu apply
#------------------------------------------------------------------------------
run_apply() {
    log_step "OpenTofu Apply"

    cd "$ENV_DIR"

    if [ "$AUTO_APPROVE" = true ]; then
        tofu apply -auto-approve tfplan
    else
        tofu apply tfplan
    fi

    rm -f tfplan

    log_success "Deployment successful!"
}

#------------------------------------------------------------------------------
# Encrypt state
#------------------------------------------------------------------------------
encrypt_state() {
    if [ "$SKIP_ENCRYPT" = true ]; then
        log_warn "State encryption skipped (--skip-encrypt)"
        return
    fi

    log_step "Encrypting state"

    cd "$ENV_DIR"

    if [ -f "tofu.tfstate" ]; then
        log_info "Encrypting tofu.tfstate..."
        sops -e tofu.tfstate > tofu.tfstate.enc
        rm -f tofu.tfstate tofu.tfstate.backup
        log_success "Encrypted: tofu.tfstate.enc"
    fi

    # Also encrypt tfvars
    if [ -f "tofu.tfvars" ]; then
        log_info "Encrypting tofu.tfvars..."
        sops -e tofu.tfvars > tofu.tfvars.enc
        rm -f tofu.tfvars
        log_success "Encrypted: tofu.tfvars.enc"
    fi
}

#------------------------------------------------------------------------------
# Show result
#------------------------------------------------------------------------------
show_result() {
    log_step "Deployment result"

    cd "$ENV_DIR"

    echo ""
    tofu output -json | jq -r '
        "VM IP:        " + .vm_ip_address.value,
        "SSH:          " + .ssh_command.value,
        "APEX URL:     " + .apex_url.value
    '
    echo ""

    log_success "Oracle APEX deployment complete!"
    echo ""
    echo -e "${CYAN}Useful commands:${NC}"
    echo "  SSH:     $(tofu output -raw ssh_command)"
    echo "  Logs:    $(tofu output -raw ssh_command) 'podman logs -f apex-prod-server'"
    echo "  Status:  $(tofu output -raw ssh_command) 'podman ps'"
    echo ""
}

#------------------------------------------------------------------------------
# List workspaces
#------------------------------------------------------------------------------
list_workspaces() {
    log_step "Existing workspaces"

    cd "$ENV_DIR"

    if [ ! -d ".tofu" ]; then
        tofu init -input=false > /dev/null 2>&1
    fi

    tofu workspace list

    echo ""
    log_info "Usage: $0 <workspace-name> to deploy"
}

#------------------------------------------------------------------------------
# Destroy workspace
#------------------------------------------------------------------------------
destroy_workspace() {
    log_step "Destroying workspace: $WORKSPACE_NAME"

    cd "$ENV_DIR"

    # Decrypt
    decrypt_config

    # Init and switch workspace
    tofu init -input=false
    tofu workspace select "$WORKSPACE_NAME" 2>/dev/null || {
        log_error "Workspace not found: $WORKSPACE_NAME"
        exit 1
    }

    # Confirmation
    if [ "$AUTO_APPROVE" = false ]; then
        log_warn "This will DELETE the VM and all data!"
        read -rp "Are you sure you want to delete '$WORKSPACE_NAME' workspace? [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            log_warn "Deletion cancelled"
            exit 0
        fi
    fi

    # Destroy
    if [ "$AUTO_APPROVE" = true ]; then
        tofu destroy -auto-approve -var="vm_hostname=${WORKSPACE_NAME}"
    else
        tofu destroy -var="vm_hostname=${WORKSPACE_NAME}"
    fi

    # Delete workspace
    tofu workspace select default
    tofu workspace delete "$WORKSPACE_NAME"

    log_success "Workspace deleted: $WORKSPACE_NAME"

    # Re-encrypt
    encrypt_state
}

#------------------------------------------------------------------------------
# Cleanup trap
#------------------------------------------------------------------------------
cleanup() {
    local exit_code=$?

    if [ $exit_code -ne 0 ]; then
        log_error "An error occurred (exit code: $exit_code)"

        # Encrypt state even on error
        if [ -f "${ENV_DIR}/tofu.tfstate" ]; then
            log_warn "Encrypting state despite error..."
            cd "$ENV_DIR"
            sops -e tofu.tfstate > tofu.tfstate.enc 2>/dev/null || true
            rm -f tofu.tfstate tofu.tfstate.backup 2>/dev/null || true
        fi
    fi

    # Delete plan file
    rm -f "${ENV_DIR}/tfplan" 2>/dev/null || true

    exit $exit_code
}

trap cleanup EXIT

#------------------------------------------------------------------------------
# Main
#------------------------------------------------------------------------------
main() {
    echo -e "${CYAN}"
    echo "╔═══════════════════════════════════════════════════════════════╗"
    echo "║         Oracle APEX Proxmox Deployment Script                 ║"
    echo "╚═══════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"

    parse_args "$@"
    check_prerequisites
    decrypt_config
    get_workspace_name
    init_tofu
    run_plan
    run_apply
    encrypt_state
    show_result
}

main "$@"
