#!/usr/bin/env bash
# Convenience wrapper for running the test suite
# Usage:
#   ./run_tests.sh              Run all tests
#   ./run_tests.sh basics       Run only shell basics tests
#   ./run_tests.sh perms        Run only permissions tests
#   ./run_tests.sh redirects    Run only redirections tests
#   ./run_tests.sh processes    Run only process/signal tests
#   ./run_tests.sh twice        Run all tests twice (idempotency check)
#   ./run_tests.sh regression   Run only regression-detecting tests

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Check bats
if ! command -v bats &>/dev/null; then
    echo -e "${RED}ERROR: bats not found. Run 'make install-deps' first.${NC}"
    exit 1
fi

# Clean up any leftover artifacts from previous test runs
cleanup_stale_artifacts() {
    rm -rf /tmp/holberton 2>/dev/null || true
    rm -f /tmp/betty 2>/dev/null || true
    rm -rf /tmp/holberton-test-* 2>/dev/null || true
    rm -f /var/run/holbertonscript.pid 2>/dev/null || true
}

# Print test summary
print_summary() {
    local total="$1"
    local passed="$2"
    local failed="$3"
    local skipped="$4"
    local duration="$5"

    echo ""
    echo -e "${CYAN}════════════════════════════════════════════════${NC}"
    echo -e "${CYAN}  TEST SUMMARY${NC}"
    echo -e "${CYAN}════════════════════════════════════════════════${NC}"
    echo -e "  Total:   $total"
    echo -e "  ${GREEN}Passed:  $passed${NC}"
    if [ "$failed" -gt 0 ]; then
        echo -e "  ${RED}Failed:  $failed${NC}"
    else
        echo -e "  Failed:  $failed"
    fi
    echo -e "  Skipped: $skipped"
    echo -e "  Time:    ${duration}s"
    echo -e "${CYAN}════════════════════════════════════════════════${NC}"
}

# Run a single test file
run_single() {
    local file="$1"
    local label="$2"

    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}  $label${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    local start_time
    start_time="$(date +%s)"

    local result
    if result="$(bats --tap "tests/$file" 2>&1)"; then
        echo "$result"
        local end_time
        end_time="$(date +%s)"
        echo -e "${GREEN}  ✓ All tests passed ($(( end_time - start_time ))s)${NC}"
        return 0
    else
        echo "$result"
        local end_time
        end_time="$(date +%s)"
        echo -e "${RED}  ✗ Some tests failed ($(( end_time - start_time ))s)${NC}"
        echo ""
        echo -e "${YELLOW}  Diagnostic tips:${NC}"
        echo "    - Look for 'DIAG:' lines in test output for context"
        echo "    - Check if /tmp/holberton or /tmp/betty exist from a previous run"
        echo "    - Try 'make clean' before rerunning"
        return 1
    fi
}

# ============================================================================
# MAIN
# ============================================================================

echo -e "${CYAN}Holberton Shell Exercises — Regression Test Suite${NC}"
echo -e "${CYAN}$(date '+%Y-%m-%d %H:%M:%S')${NC}"
echo ""

# Always clean stale artifacts before running
cleanup_stale_artifacts

START_TIME="$(date +%s)"
FAILED=0

case "${1:-all}" in
    basics|0x00)
        run_single "0x00-shell_basics.bats" "0x00 — Shell Basics" || FAILED=1
        ;;
    perms|permissions|0x01)
        run_single "0x01-shell_permissions.bats" "0x01 — Shell Permissions" || FAILED=1
        ;;
    redirects|redirections|0x02)
        run_single "0x02-shell_redirections.bats" "0x02 — Shell Redirections" || FAILED=1
        ;;
    processes|signals|0x05)
        run_single "0x05-processes_and_signals.bats" "0x05 — Processes & Signals" || FAILED=1
        ;;
    regression)
        echo -e "${YELLOW}Running regression-specific tests...${NC}"
        bats --filter "FAILS|RERUN|idempotent|rerun|leftover|chain" tests/*.bats || FAILED=1
        ;;
    twice)
        echo -e "${YELLOW}=== FIRST RUN ===${NC}"
        bats --tap tests/*.bats || FAILED=1

        cleanup_stale_artifacts

        echo ""
        echo -e "${YELLOW}=== SECOND RUN (idempotency check) ===${NC}"
        bats --tap tests/*.bats || FAILED=1
        ;;
    all|"")
        for f in tests/*.bats; do
            local_name="$(basename "$f" .bats)"
            run_single "$(basename "$f")" "$local_name" || FAILED=1
            echo ""
            # Clean between test files to prevent cross-contamination
            cleanup_stale_artifacts
        done
        ;;
    *)
        echo "Unknown target: $1"
        echo "Usage: $0 [basics|perms|redirects|processes|regression|twice|all]"
        exit 1
        ;;
esac

END_TIME="$(date +%s)"
TOTAL_TIME=$(( END_TIME - START_TIME ))

echo ""
if [ "$FAILED" -eq 0 ]; then
    echo -e "${GREEN}✓ All test suites completed successfully (${TOTAL_TIME}s)${NC}"
else
    echo -e "${RED}✗ Some test suites had failures (${TOTAL_TIME}s)${NC}"
    echo -e "${YELLOW}  Run './run_tests.sh twice' to check if failures are reproducible${NC}"
fi

exit "$FAILED"
