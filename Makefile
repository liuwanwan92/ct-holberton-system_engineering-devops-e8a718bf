.PHONY: test test-all test-basics test-permissions test-redirections test-processes \
       test-quick test-verbose install-deps clean help

# ============================================================================
# CONFIGURATION
# ============================================================================

BATS := vendor/bats/bin/bats
BATS_FALLBACK := bats
TEST_DIR := tests
TEST_FILES := $(wildcard $(TEST_DIR)/*.bats)

# Use local bats if available, fall back to system bats
ifeq ($(wildcard $(BATS)),)
	BATS := $(BATS_FALLBACK)
endif

# Colors for terminal output
RED := \033[0;31m
GREEN := \033[0;32m
YELLOW := \033[1;33m
BLUE := \033[0;34m
NC := \033[0m # No Color

# ============================================================================
# MAIN TARGETS
# ============================================================================

help: ## Show this help message
	@echo "$(BLUE)Holberton Shell Exercises — Test Suite$(NC)"
	@echo ""
	@echo "$(GREEN)Usage:$(NC)"
	@echo "  make test                    Run all tests"
	@echo "  make test-quick              Run tests (stop on first failure)"
	@echo "  make test-verbose            Run tests with verbose output"
	@echo "  make test-basics             Run 0x00-shell_basics tests only"
	@echo "  make test-permissions        Run 0x01-shell_permissions tests only"
	@echo "  make test-redirections       Run 0x02-shell_redirections tests only"
	@echo "  make test-processes          Run 0x05-processes_and_signals tests only"
	@echo "  make test-twice              Run all tests twice (idempotency check)"
	@echo ""
	@echo "$(GREEN)Maintenance:$(NC)"
	@echo "  make clean                   Clean up temporary files"
	@echo "  make install-deps            Install bats if missing"
	@echo ""

test: test-all ## Run all tests (alias)

test-all: ## Run all test files
	@echo "$(BLUE)Running all tests...$(NC)"
	@$(BATS) --tap $(TEST_DIR)/*.bats
	@echo "$(GREEN)All tests completed.$(NC)"

test-quick: ## Run all tests, stop on first failure
	@$(BATS) --tap $(TEST_DIR)/*.bats || exit 1

test-verbose: ## Run all tests with verbose output
	@$(BATS) $(TEST_DIR)/*.bats

# ============================================================================
# PER-TOPIC TARGETS
# ============================================================================

test-basics: ## Run 0x00-shell_basics tests
	@echo "$(BLUE)Testing: 0x00-shell_basics$(NC)"
	@$(BATS) $(TEST_DIR)/0x00-shell_basics.bats

test-permissions: ## Run 0x01-shell_permissions tests
	@echo "$(BLUE)Testing: 0x01-shell_permissions$(NC)"
	@$(BATS) $(TEST_DIR)/0x01-shell_permissions.bats

test-redirections: ## Run 0x02-shell_redirections tests
	@echo "$(BLUE)Testing: 0x02-shell_redirections$(NC)"
	@$(BATS) $(TEST_DIR)/0x02-shell_redirections.bats

test-processes: ## Run 0x05-processes_and_signals tests
	@echo "$(BLUE)Testing: 0x05-processes_and_signals$(NC)"
	@$(BATS) $(TEST_DIR)/0x05-processes_and_signals.bats

# ============================================================================
# REGRESSION / IDEMPOTENCY TARGETS
# ============================================================================

test-twice: ## Run all tests twice to verify idempotency
	@echo "$(YELLOW)=== FIRST RUN ===$(NC)"
	@$(BATS) --tap $(TEST_DIR)/*.bats
	@echo ""
	@echo "$(YELLOW)=== SECOND RUN (should produce identical results) ===$(NC)"
	@$(BATS) --tap $(TEST_DIR)/*.bats
	@echo "$(GREEN)Both runs completed. Compare outputs above.$(NC)"

test-regression: ## Run only tests that detect known regressions
	@echo "$(YELLOW)Running regression-specific tests...$(NC)"
	@$(BATS) --filter "FAILS|RERUN|idempotent|rerun|leftover|chain" $(TEST_DIR)/*.bats

# ============================================================================
# MAINTENANCE
# ============================================================================

install-deps: ## Install bats if not already installed
	@which $(BATS) >/dev/null 2>&1 || { \
		echo "$(YELLOW)Installing bats...$(NC)"; \
		npm install -g bats 2>/dev/null || \
		(echo "npm not available, trying apt..." && sudo apt-get install -y bats) || \
		(echo "apt not available, cloning from git..." && \
		 git clone https://github.com/bats-core/bats-core.git /tmp/bats && \
		 cd /tmp/bats && sudo ./install.sh /usr/local); \
	}
	@echo "$(GREEN)bats is available: $$(which $(BATS))$(NC)"

clean: ## Clean up temporary files and leftover test artifacts
	@echo "$(YELLOW)Cleaning up...$(NC)"
	rm -rf /tmp/holberton 2>/dev/null || true
	rm -f /tmp/betty 2>/dev/null || true
	rm -rf /tmp/holberton-test-* 2>/dev/null || true
	rm -f /var/run/holbertonscript.pid 2>/dev/null || true
	@echo "$(GREEN)Cleanup complete.$(NC)"
