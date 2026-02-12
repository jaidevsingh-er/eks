# Makefile for EKS Infrastructure Deployment

.PHONY: help init plan apply destroy format validate clean

ENVIRONMENTS := dev staging prod
TERRAGRUNT_DIR := $(CURDIR)

help:
	@echo "EKS Infrastructure Deployment - Available Commands"
	@echo ""
	@echo "Usage: make [target] ENV=<environment>"
	@echo ""
	@echo "Targets:"
	@echo "  init              - Initialize Terragrunt for environment"
	@echo "  plan              - Show planned changes"
	@echo "  apply             - Apply Terraform configuration"
	@echo "  destroy           - Destroy infrastructure (DESTRUCTIVE)"
	@echo "  validate          - Validate Terraform configuration"
	@echo "  format            - Format Terraform files"
	@echo "  clean             - Clean Terragrunt cache"
	@echo "  graph             - Show dependency graph"
	@echo "  output            - Show Terraform outputs"
	@echo ""
	@echo "Environments: $(ENVIRONMENTS)"
	@echo ""
	@echo "Examples:"
	@echo "  make init ENV=dev"
	@echo "  make plan ENV=staging"
	@echo "  make apply ENV=prod"

check-env:
	@if [ -z "$(ENV)" ]; then \
		echo "ERROR: ENV variable not set"; \
		echo "Usage: make init ENV=dev"; \
		exit 1; \
	fi
	@if ! echo "$(ENVIRONMENTS)" | grep -q "$(ENV)"; then \
		echo "ERROR: Invalid environment '$(ENV)'"; \
		echo "Valid environments: $(ENVIRONMENTS)"; \
		exit 1; \
	fi

init: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt init

plan: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt plan

apply: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt apply

destroy: check-env
	@echo "WARNING: This will destroy all infrastructure in $(ENV) environment!"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
		terragrunt destroy; \
	else \
		echo "Aborted."; \
	fi

validate: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt validate

format:
	terragrunt hclfmt $(TERRAGRUNT_DIR)

clean: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	rm -rf .terragrunt-cache .terraform terraform.tfstate* *.tfstate*

graph: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt graph-dependencies

output: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt output

state-list: check-env
	cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && \
	terragrunt state list

kubeconfig: check-env
	@CLUSTER_NAME=$$(cd $(TERRAGRUNT_DIR)/envs/$(ENV)/terraform && terragrunt output -raw cluster_id); \
	echo "Updating kubeconfig for cluster: $$CLUSTER_NAME"; \
	aws eks update-kubeconfig --region us-east-1 --name $$CLUSTER_NAME; \
	echo "✓ Kubeconfig updated. Run 'kubectl get nodes' to verify."

.PHONY: all-init all-plan all-apply
all-init:
	@for env in $(ENVIRONMENTS); do \
		echo "Initializing $$env..."; \
		$(MAKE) init ENV=$$env; \
	done

all-plan:
	@for env in $(ENVIRONMENTS); do \
		echo "Planning $$env..."; \
		$(MAKE) plan ENV=$$env; \
	done

all-apply:
	@echo "WARNING: This will deploy to ALL environments!"
	@read -p "Are you sure? [y/N] " -n 1 -r; \
	echo; \
	if [[ $$REPLY =~ ^[Yy]$$ ]]; then \
		for env in $(ENVIRONMENTS); do \
			echo "Applying $$env..."; \
			$(MAKE) apply ENV=$$env; \
		done; \
	else \
		echo "Aborted."; \
	fi
