# Makefile for wasi:otel-sdk WIT package management
# Automates version bumping, building, and publishing workflows

# Current version (update this manually or use version-bump-* targets)
VERSION := 0.1.0-alpha.3

# Package metadata
PACKAGE_NAME := wasi:otel-sdk
REGISTRY := ghcr.io/wasmcp/wasi/otel-sdk

# Build artifacts
WIT_DIR := wit
TARGET_DIR := target
PACKAGE_FILE := $(TARGET_DIR)/$(PACKAGE_NAME)@$(VERSION).wasm

# Color output
GREEN := \033[0;32m
BLUE := \033[0;34m
YELLOW := \033[1;33m
NC := \033[0m # No Color

.PHONY: help
help: ## Show this help message
	@echo "$(BLUE)wasi:otel-sdk WIT Package Management$(NC)"
	@echo ""
	@echo "$(GREEN)Available targets:$(NC)"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}'

.PHONY: version
version: ## Show current version
	@echo "$(GREEN)Current version:$(NC) $(VERSION)"

.PHONY: validate
validate: ## Validate WIT files without building
	@echo "$(BLUE)Validating WIT files...$(NC)"
	wasm-tools component wit $(WIT_DIR)/
	@echo "$(GREEN)✓ WIT validation successful$(NC)"

.PHONY: build
build: ## Build WIT package
	@echo "$(BLUE)Building WIT package version $(VERSION)...$(NC)"
	@mkdir -p $(TARGET_DIR)
	wkg wit build -d $(WIT_DIR) -o "$(PACKAGE_FILE)"
	@echo "$(GREEN)✓ Built: $(PACKAGE_FILE)$(NC)"
	@ls -lh "$(PACKAGE_FILE)"

.PHONY: publish
publish: build ## Build and publish to GitHub Container Registry
	@echo "$(BLUE)Publishing $(VERSION) to $(REGISTRY)...$(NC)"
	wkg oci push $(REGISTRY):$(VERSION) "$(PACKAGE_FILE)"
	@echo "$(GREEN)✓ Published: $(REGISTRY):$(VERSION)$(NC)"

.PHONY: clean
clean: ## Remove built WIT packages
	@echo "$(BLUE)Cleaning build artifacts...$(NC)"
	rm -rf $(TARGET_DIR)
	@echo "$(GREEN)✓ Cleaned build artifacts$(NC)"

.PHONY: update-version
update-version: ## Update version in all WIT files (use VERSION=x.y.z-alpha.n)
	@if [ -z "$(NEW_VERSION)" ]; then \
		echo "$(YELLOW)Error: NEW_VERSION not specified$(NC)"; \
		echo "Usage: make update-version NEW_VERSION=0.1.0-alpha.4"; \
		exit 1; \
	fi
	@echo "$(BLUE)Updating version to $(NEW_VERSION)...$(NC)"
	@sed -i '' 's/version = ".*"/version = "$(NEW_VERSION)"/' $(WIT_DIR)/deps.toml
	@sed -i '' 's/package wasi:otel-sdk@.*/package wasi:otel-sdk@$(NEW_VERSION);/' $(WIT_DIR)/common.wit
	@sed -i '' 's/package wasi:otel-sdk@.*/package wasi:otel-sdk@$(NEW_VERSION);/' $(WIT_DIR)/trace.wit
	@sed -i '' 's/package wasi:otel-sdk@.*/package wasi:otel-sdk@$(NEW_VERSION);/' $(WIT_DIR)/logs.wit
	@sed -i '' 's/package wasi:otel-sdk@.*/package wasi:otel-sdk@$(NEW_VERSION);/' $(WIT_DIR)/metrics.wit
	@sed -i '' 's/package wasi:otel-sdk@.*/package wasi:otel-sdk@$(NEW_VERSION);/' $(WIT_DIR)/world.wit
	@sed -i '' 's/VERSION := .*/VERSION := $(NEW_VERSION)/' Makefile
	@echo "$(GREEN)✓ Updated version to $(NEW_VERSION)$(NC)"

.PHONY: bump-alpha
bump-alpha: ## Bump to next alpha version (0.1.0-alpha.3 -> 0.1.0-alpha.4)
	$(eval CURRENT := $(shell grep 'version = ' $(WIT_DIR)/deps.toml | sed 's/.*= "\(.*\)"/\1/'))
	$(eval ALPHA_NUM := $(shell echo $(CURRENT) | sed 's/.*alpha\.\([0-9]*\)/\1/'))
	$(eval NEXT_ALPHA := $(shell echo $$(($(ALPHA_NUM) + 1))))
	$(eval NEW_VER := $(shell echo $(CURRENT) | sed 's/alpha\.[0-9]*/alpha.$(NEXT_ALPHA)/'))
	@echo "$(BLUE)Bumping $(CURRENT) -> $(NEW_VER)$(NC)"
	@$(MAKE) update-version NEW_VERSION=$(NEW_VER)

.PHONY: release-full
release-full: validate build publish ## Full release: validate, build, and publish
	@echo "$(GREEN)✓ Full release complete: $(VERSION)$(NC)"

.PHONY: list-published
list-published: ## List published versions (requires crane)
	@echo "$(BLUE)Published versions:$(NC)"
	@crane ls $(REGISTRY) 2>/dev/null || echo "Install crane to list versions: brew install crane"

.DEFAULT_GOAL := help
