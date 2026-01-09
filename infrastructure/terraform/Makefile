# Oracle APEX Proxmox Infrastructure - Makefile
#
# This Makefile provides convenient commands for managing the OpenTofu
# infrastructure with SOPS encryption for sensitive files.
#
# Prerequisites:
#   - opentofu (tofu) >= 1.6.0
#   - sops >= 3.8.0
#   - age (for encryption)
#
# Setup:
#   1. Generate age key: make keygen
#   2. Copy tofu.tfvars.example to tofu.tfvars
#   3. Fill in your values
#   4. Run: make init && make plan

.PHONY: help keygen init plan apply destroy encrypt decrypt clean fmt validate

# Default environment
ENV ?= production
TF_DIR := environments/$(ENV)

# Colors
BLUE := \033[0;34m
GREEN := \033[0;32m
YELLOW := \033[1;33m
RED := \033[0;31m
NC := \033[0m

#------------------------------------------------------------------------------
# HELP
#------------------------------------------------------------------------------
help:
	@echo ""
	@echo "$(BLUE)Oracle APEX Proxmox Infrastructure$(NC)"
	@echo ""
	@echo "$(GREEN)Setup Commands:$(NC)"
	@echo "  make keygen      - Generate age encryption key"
	@echo "  make init        - Initialize OpenTofu"
	@echo ""
	@echo "$(GREEN)OpenTofu Commands:$(NC)"
	@echo "  make plan        - Plan infrastructure changes"
	@echo "  make apply       - Apply infrastructure changes"
	@echo "  make destroy     - Destroy infrastructure"
	@echo "  make output      - Show OpenTofu outputs"
	@echo ""
	@echo "$(GREEN)Security Commands:$(NC)"
	@echo "  make encrypt     - Encrypt sensitive files with SOPS"
	@echo "  make decrypt     - Decrypt sensitive files"
	@echo "  make clean       - Remove decrypted files"
	@echo ""
	@echo "$(GREEN)Utility Commands:$(NC)"
	@echo "  make fmt         - Format OpenTofu files"
	@echo "  make validate    - Validate OpenTofu configuration"
	@echo "  make ssh         - SSH to the VM"
	@echo ""
	@echo "$(YELLOW)Environment:$(NC) ENV=$(ENV)"
	@echo "  Override with: make plan ENV=staging"
	@echo ""

#------------------------------------------------------------------------------
# SETUP
#------------------------------------------------------------------------------
keygen:
	@echo "$(BLUE)Generating age encryption key...$(NC)"
	@mkdir -p ~/.config/sops/age
	@if [ ! -f ~/.config/sops/age/keys.txt ]; then \
		age-keygen -o ~/.config/sops/age/keys.txt; \
		echo "$(GREEN)Key generated at: ~/.config/sops/age/keys.txt$(NC)"; \
		echo "$(YELLOW)Add this public key to .sops.yaml:$(NC)"; \
		grep "public key:" ~/.config/sops/age/keys.txt; \
	else \
		echo "$(YELLOW)Key already exists at: ~/.config/sops/age/keys.txt$(NC)"; \
	fi

#------------------------------------------------------------------------------
# OPENTOFU
#------------------------------------------------------------------------------
init:
	@echo "$(BLUE)Initializing OpenTofu...$(NC)"
	cd $(TF_DIR) && tofu init -upgrade

plan: decrypt
	@echo "$(BLUE)Planning infrastructure...$(NC)"
	cd $(TF_DIR) && tofu plan -out=tfplan
	@$(MAKE) encrypt-state

apply: decrypt
	@echo "$(BLUE)Applying infrastructure...$(NC)"
	cd $(TF_DIR) && tofu apply tfplan
	@$(MAKE) encrypt-state
	@rm -f $(TF_DIR)/tfplan

destroy: decrypt
	@echo "$(RED)Destroying infrastructure...$(NC)"
	@read -p "Are you sure? [y/N] " confirm && [ "$$confirm" = "y" ]
	cd $(TF_DIR) && tofu destroy
	@$(MAKE) encrypt-state

output:
	@cd $(TF_DIR) && tofu output

#------------------------------------------------------------------------------
# SOPS ENCRYPTION
#------------------------------------------------------------------------------
encrypt: encrypt-tfvars encrypt-state
	@echo "$(GREEN)All sensitive files encrypted$(NC)"

decrypt: decrypt-tfvars decrypt-state
	@echo "$(GREEN)All sensitive files decrypted$(NC)"

encrypt-tfvars:
	@if [ -f $(TF_DIR)/tofu.tfvars ]; then \
		echo "$(BLUE)Encrypting tofu.tfvars...$(NC)"; \
		sops -e $(TF_DIR)/tofu.tfvars > $(TF_DIR)/tofu.tfvars.enc; \
		echo "$(GREEN)Encrypted: tofu.tfvars.enc$(NC)"; \
	fi

decrypt-tfvars:
	@if [ -f $(TF_DIR)/tofu.tfvars.enc ]; then \
		echo "$(BLUE)Decrypting tofu.tfvars...$(NC)"; \
		sops -d $(TF_DIR)/tofu.tfvars.enc > $(TF_DIR)/tofu.tfvars; \
		echo "$(GREEN)Decrypted: tofu.tfvars$(NC)"; \
	fi

encrypt-state:
	@if [ -f $(TF_DIR)/tofu.tfstate ]; then \
		echo "$(BLUE)Encrypting tofu.tfstate...$(NC)"; \
		sops -e $(TF_DIR)/tofu.tfstate > $(TF_DIR)/tofu.tfstate.enc; \
		echo "$(GREEN)Encrypted: tofu.tfstate.enc$(NC)"; \
	fi

decrypt-state:
	@if [ -f $(TF_DIR)/tofu.tfstate.enc ]; then \
		echo "$(BLUE)Decrypting tofu.tfstate...$(NC)"; \
		sops -d $(TF_DIR)/tofu.tfstate.enc > $(TF_DIR)/tofu.tfstate; \
		echo "$(GREEN)Decrypted: tofu.tfstate$(NC)"; \
	fi

clean:
	@echo "$(YELLOW)Removing decrypted sensitive files...$(NC)"
	@rm -f $(TF_DIR)/tofu.tfvars
	@rm -f $(TF_DIR)/tofu.tfstate
	@rm -f $(TF_DIR)/tofu.tfstate.backup
	@rm -f $(TF_DIR)/tfplan
	@rm -f tofu-proxmox.log
	@echo "$(GREEN)Cleaned$(NC)"

#------------------------------------------------------------------------------
# UTILITY
#------------------------------------------------------------------------------
fmt:
	@echo "$(BLUE)Formatting OpenTofu files...$(NC)"
	tofu fmt -recursive

validate: init
	@echo "$(BLUE)Validating OpenTofu configuration...$(NC)"
	cd $(TF_DIR) && tofu validate

ssh:
	@echo "$(BLUE)Connecting to VM...$(NC)"
	@cd $(TF_DIR) && tofu output -raw ssh_command | sh

#------------------------------------------------------------------------------
# DEVELOPMENT
#------------------------------------------------------------------------------
dev-init:
	@$(MAKE) init ENV=dev

dev-plan:
	@$(MAKE) plan ENV=dev

dev-apply:
	@$(MAKE) apply ENV=dev

staging-init:
	@$(MAKE) init ENV=staging

staging-plan:
	@$(MAKE) plan ENV=staging

staging-apply:
	@$(MAKE) apply ENV=staging
