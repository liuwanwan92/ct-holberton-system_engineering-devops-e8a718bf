#!/usr/bin/env bash
# Shared test infrastructure for Holberton School shell exercises
# Provides: CRLF handling, isolated sandboxes, assertions with diagnostics,
# pollution helpers for testing edge cases

# Strict mode
set -euo pipefail

# ============================================================================
# GLOBALS
# ============================================================================

# Repository root (absolute path)
REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"

# Test sandbox directory (created fresh for each test)
TEST_SANDBOX=""

# Original working directory (to restore after each test)
ORIGINAL_PWD=""

# ============================================================================
# SETUP / TEARDOWN
# ============================================================================

# Call this in your test file's setup() function
common_setup() {
    # Save original directory
    ORIGINAL_PWD="$(pwd)"

    # Create isolated sandbox
    TEST_SANDBOX="$(mktemp -d "${BATS_TMPDIR}/holberton-test-XXXXXX")"

    # Create hidden subdir for test helper temp files
    # (dotfiles are excluded from glob *, preventing helper files from
    #  interfering with scripts that use glob patterns)
    TEST_HELPER_TMPDIR="$TEST_SANDBOX/.bats_helper"
    mkdir -p "$TEST_HELPER_TMPDIR"

    cd "$TEST_SANDBOX"

    # Disable git safety (some scripts might trigger git commands)
    export GIT_CEILING_DIRECTORIES="$TEST_SANDBOX"
}

# Call this in your test file's teardown() function
common_teardown() {
    # Return to original directory
    cd "$ORIGINAL_PWD"

    # Clean up sandbox
    if [[ -n "$TEST_SANDBOX" && -d "$TEST_SANDBOX" ]]; then
        chmod -R u+rw "$TEST_SANDBOX" 2>/dev/null || true
        rm -rf "$TEST_SANDBOX"
    fi
}

# ============================================================================
# SCRIPT EXECUTION
# ============================================================================

# Execute a script from the repo, handling CRLF line endings
# Usage: run_script <relative-path-to-script> [args...]
# Sets: $status, $output, $stderr
run_script() {
    local script_path="$REPO_ROOT/$1"
    shift

    if [[ ! -f "$script_path" ]]; then
        echo "ERROR: Script not found: $script_path" >&2
        status=1
        output=""
        stderr="Script not found"
        return 1
    fi

    # Strip CRLF and execute (handles Windows line endings)
    # All temp files go in .bats_helper/ so glob * doesn't see them
    local tmp_script
    tmp_script="$(mktemp "${TEST_HELPER_TMPDIR}/script-XXXXXX")"
    sed 's/\r$//' "$script_path" > "$tmp_script"
    chmod +x "$tmp_script"

    # Capture stdout and stderr to temp files (avoids subshell set -e issues)
    local stdout_file stderr_file
    stdout_file="$(mktemp "${TEST_HELPER_TMPDIR}/stdout-XXXXXX")"
    stderr_file="$(mktemp "${TEST_HELPER_TMPDIR}/stderr-XXXXXX")"

    # Execute and capture.
    # Use "|| true" because bats uses `trap ERR` internally which fires
    # even when `set +e` is active. The "|| true" prevents the ERR trap
    # from firing while still letting us capture the real exit code.
    "$tmp_script" "$@" >"$stdout_file" 2>"$stderr_file" || status=$?
    status=${status:-0}

    output="$(cat "$stdout_file")"
    stderr="$(cat "$stderr_file")"
    rm -f "$tmp_script" "$stdout_file" "$stderr_file"
}

# Execute a script and expect it to succeed
# Usage: run_script_ok <relative-path> [args...]
run_script_ok() {
    run_script "$@"
    if [[ $status -ne 0 ]]; then
        echo "Expected success but got exit code $status" >&2
        echo "stdout: $output" >&2
        echo "stderr: $stderr" >&2
        return 1
    fi
}

# Execute a script and expect it to fail
# Usage: run_script_fail <relative-path> [args...]
run_script_fail() {
    run_script "$@"
    if [[ $status -eq 0 ]]; then
        echo "Expected failure but script succeeded" >&2
        echo "stdout: $output" >&2
        return 1
    fi
}

# ============================================================================
# FILESYSTEM ASSERTIONS
# ============================================================================

# Assert a file exists
assert_file_exists() {
    local path="$1"
    if [[ ! -e "$path" ]]; then
        echo "FAIL: File does not exist: $path" >&2
        dump_diagnostics "$(dirname "$path")"
        return 1
    fi
}

# Assert a file does not exist
assert_file_not_exists() {
    local path="$1"
    if [[ -e "$path" ]]; then
        echo "FAIL: File exists but should not: $path" >&2
        ls -la "$path" >&2
        return 1
    fi
}

# Assert a directory exists
assert_dir_exists() {
    local path="$1"
    if [[ ! -d "$path" ]]; then
        echo "FAIL: Directory does not exist: $path" >&2
        dump_diagnostics "$(dirname "$path")"
        return 1
    fi
}

# Assert a directory does not exist
assert_dir_not_exists() {
    local path="$1"
    if [[ -d "$path" ]]; then
        echo "FAIL: Directory exists but should not: $path" >&2
        ls -la "$path" >&2
        return 1
    fi
}

# Assert a symlink exists
assert_symlink_exists() {
    local path="$1"
    if [[ ! -L "$path" ]]; then
        echo "FAIL: Symlink does not exist: $path" >&2
        if [[ -e "$path" ]]; then
            echo "  (file exists but is not a symlink)" >&2
            ls -la "$path" >&2
        else
            dump_diagnostics "$(dirname "$path")"
        fi
        return 1
    fi
}

# Assert a symlink points to a specific target
assert_symlink_target() {
    local path="$1"
    local expected_target="$2"

    assert_symlink_exists "$path" || return 1

    local actual_target
    actual_target="$(readlink "$path")"
    if [[ "$actual_target" != "$expected_target" ]]; then
        echo "FAIL: Symlink target mismatch" >&2
        echo "  Path: $path" >&2
        echo "  Expected: $expected_target" >&2
        echo "  Actual:   $actual_target" >&2
        return 1
    fi
}

# Assert file permissions (octal mode)
assert_permissions() {
    local path="$1"
    local expected_mode="$2"

    if [[ ! -e "$path" && ! -L "$path" ]]; then
        echo "FAIL: Cannot check permissions - file does not exist: $path" >&2
        return 1
    fi

    local actual_mode
    actual_mode="$(stat -c '%a' "$path" 2>/dev/null || stat -f '%Lp' "$path" 2>/dev/null)"

    if [[ "$actual_mode" != "$expected_mode" ]]; then
        echo "FAIL: Permission mismatch for $path" >&2
        echo "  Expected: $expected_mode" >&2
        echo "  Actual:   $actual_mode" >&2
        ls -la "$path" >&2
        return 1
    fi
}

# Assert file owner
assert_owner() {
    local path="$1"
    local expected_owner="$2"

    if [[ ! -e "$path" && ! -L "$path" ]]; then
        echo "FAIL: Cannot check owner - file does not exist: $path" >&2
        return 1
    fi

    local actual_owner
    actual_owner="$(stat -c '%U' "$path" 2>/dev/null || stat -f '%Su' "$path" 2>/dev/null)"

    if [[ "$actual_owner" != "$expected_owner" ]]; then
        echo "FAIL: Owner mismatch for $path" >&2
        echo "  Expected: $expected_owner" >&2
        echo "  Actual:   $actual_owner" >&2
        return 1
    fi
}

# Assert file group
assert_group() {
    local path="$1"
    local expected_group="$2"

    if [[ ! -e "$path" && ! -L "$path" ]]; then
        echo "FAIL: Cannot check group - file does not exist: $path" >&2
        return 1
    fi

    local actual_group
    actual_group="$(stat -c '%G' "$path" 2>/dev/null || stat -f '%Sg' "$path" 2>/dev/null)"

    if [[ "$actual_group" != "$expected_group" ]]; then
        echo "FAIL: Group mismatch for $path" >&2
        echo "  Expected: $expected_group" >&2
        echo "  Actual:   $actual_group" >&2
        return 1
    fi
}

# Assert file has execute permission for user
assert_executable() {
    local path="$1"
    if [[ ! -x "$path" ]]; then
        echo "FAIL: File is not executable: $path" >&2
        ls -la "$path" >&2
        return 1
    fi
}

# Assert file does not have execute permission for user
assert_not_executable() {
    local path="$1"
    if [[ -x "$path" ]]; then
        echo "FAIL: File is executable but should not be: $path" >&2
        ls -la "$path" >&2
        return 1
    fi
}

# Assert file content matches expected
assert_file_content() {
    local path="$1"
    local expected="$2"

    assert_file_exists "$path" || return 1

    local actual
    actual="$(cat "$path")"
    if [[ "$actual" != "$expected" ]]; then
        echo "FAIL: File content mismatch: $path" >&2
        echo "  Expected: $(echo "$expected" | head -c 100)" >&2
        echo "  Actual:   $(echo "$actual" | head -c 100)" >&2
        return 1
    fi
}

# Assert current working directory
assert_cwd() {
    local expected="$1"
    local actual
    actual="$(pwd)"
    if [[ "$actual" != "$expected" ]]; then
        echo "FAIL: Working directory mismatch" >&2
        echo "  Expected: $expected" >&2
        echo "  Actual:   $actual" >&2
        return 1
    fi
}

# ============================================================================
# POLLUTION HELPERS
# ============================================================================

# Create a file with specific permissions
pollute_file() {
    local path="$1"
    local mode="${2:-644}"
    touch "$path"
    chmod "$mode" "$path"
}

# Create a directory with specific permissions
pollute_dir() {
    local path="$1"
    local mode="${2:-755}"
    mkdir -p "$path"
    chmod "$mode" "$path"
}

# Create a symlink (possibly broken)
pollute_symlink() {
    local path="$1"
    local target="$2"
    ln -s "$target" "$path"
}

# Create a file owned by current user (simulates leftover from previous run)
pollute_leftover() {
    local path="$1"
    local content="${2:-}"
    echo "$content" > "$path"
}

# Make a file read-only
pollute_readonly() {
    local path="$1"
    chmod a-w "$path"
}

# Make a directory read-only
pollute_readonly_dir() {
    local path="$1"
    chmod a-w "$path"
}

# ============================================================================
# DIAGNOSTIC HELPERS
# ============================================================================

# Dump diagnostic information for a directory
dump_diagnostics() {
    local dir="${1:-.}"
    echo "=== DIAGNOSTICS ===" >&2
    echo "Directory: $dir" >&2
    echo "Contents:" >&2
    ls -la "$dir" 2>&1 | sed 's/^/  /' >&2
    echo "Current user: $(whoami)" >&2
    echo "Current directory: $(pwd)" >&2
    echo "===================" >&2
}

# Dump full environment state (for debugging)
dump_environment() {
    echo "=== ENVIRONMENT ===" >&2
    echo "PWD: $(pwd)" >&2
    echo "USER: $(whoami)" >&2
    echo "HOME: ${HOME:-unset}" >&2
    echo "PATH: ${PATH:-unset}" >&2
    echo "TEST_SANDBOX: ${TEST_SANDBOX:-unset}" >&2
    echo "===================" >&2
}

# ============================================================================
# UTILITY FUNCTIONS
# ============================================================================

# Get the current user's name
current_user() {
    whoami
}

# Get the current user's primary group
current_group() {
    id -gn
}

# Check if running as root
is_root() {
    [[ "$(id -u)" -eq 0 ]]
}

# Skip test if not running as root
skip_if_not_root() {
    if ! is_root; then
        skip "Test requires root privileges"
    fi
}

# Skip test if running on Windows (MSYS2/MinGW)
skip_on_windows() {
    if [[ "$OSTYPE" =~ ^msys ]] || [[ "$OSTYPE" =~ ^cygwin ]]; then
        skip "Test not supported on Windows"
    fi
}

# Create a mock file structure for testing
create_mock_structure() {
    local base_dir="${1:-.}"
    mkdir -p "$base_dir/dir1/subdir1"
    mkdir -p "$base_dir/dir2"
    touch "$base_dir/file1.txt"
    touch "$base_dir/file2.log"
    touch "$base_dir/dir1/file3.txt"
    touch "$base_dir/dir1/subdir1/file4.txt"
}
