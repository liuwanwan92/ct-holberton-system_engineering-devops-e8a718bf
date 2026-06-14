# Regression/Self-Check Testing Framework Design
## For ALX/Holberton System Engineering & DevOps Repository

---

## 1. FILE LAYOUT

```
tests/
├── run_tests.sh                        # Global test runner (entry point)
├── config.sh                           # Global configuration constants
├── lib/
│   ├── assert.sh                       # Assertion functions (17 assertions)
│   ├── sandbox.sh                      # Temp-dir sandbox lifecycle
│   ├── script_runner.sh                # CRLF-aware script execution + timeout
│   ├── crlf.sh                         # CRLF detection and stripping
│   ├── tap.sh                          # TAP v13 protocol output + counters
│   ├── preconditions.sh                # File/user/group setup helpers
│   └── env_utils.sh                    # Env var management for tests
├── suites/
│   ├── test_0x00_shell_basics.sh       # 19 scripts tested
│   ├── test_0x01_shell_permissions.sh  # 22 scripts tested
│   ├── test_0x02_shell_redirections.sh # 23 scripts tested
│   ├── test_0x03_shell_variables.sh    # 16 scripts tested
│   ├── test_0x04_loops.sh             # 13 scripts tested
│   ├── test_0x05_processes.sh         # 12 scripts tested
│   ├── test_0x06_regex_ruby.sh        # 9 scripts tested
│   └── test_0x0D_puppet.sh            # 3 manifests tested (syntax only)
├── skip_list.sh                        # Documents why certain dirs are skipped
└── docs/
    ├── ARCHITECTURE.md                 # System design overview
    ├── WRITING_TESTS.md               # How to add new tests
    └── KNOWN_ISSUES.md                 # Catalog of script bugs found
```

### Why this layout:
- `tests/` at repo root: clearly separated from exercise content, won't interfere with ALX auto-graders
- `lib/` split by concern: each file has one job, easy to source individually or as a bundle
- `suites/` mirrors topic dirs: one test file per exercise category, easy to run one category
- `skip_list.sh` as documentation: explains which directories are intentionally untested and why
- `docs/` under tests/: keeps test documentation co-located with the framework

### Files NOT created (intentional):
- No Makefile — `run_tests.sh` is the single entry point, pure bash
- No bats/shunit2 — zero external dependencies
- No test fixtures directory — fixtures are generated inline via `preconditions.sh`

---

## 2. CORE LIBRARY FUNCTIONS

### 2.1 — `tests/config.sh`

```bash
#!/usr/bin/env bash
# tests/config.sh — Global configuration
# Sourced by run_tests.sh and all test suites.

# ── Paths ──────────────────────────────────────────────
if [[ -z "${REPO_ROOT:-}" ]]; then
    REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
TESTS_DIR="${REPO_ROOT}/tests"
LIB_DIR="${TESTS_DIR}/lib"

# ── Timeouts (milliseconds) ────────────────────────────
TEST_TIMEOUT_MS=5000
SUITE_TIMEOUT_MS=60000
CLOCK_TEST_TIMEOUT_MS=10000   # 7-clock generates 780 lines

# ── Sandbox ────────────────────────────────────────────
SANDBOX_BASE="${TMPDIR:-/tmp}/alx_test_sandboxes"

# ── CRLF ───────────────────────────────────────────────
CRLF_FIX_MODE="transparent"   # "transparent" | "warn" | "fail"

# ── Colors (disabled if not a terminal) ────────────────
if [[ -t 1 ]]; then
    COLOR_RED='\033[0;31m'; COLOR_GREEN='\033[0;32m'
    COLOR_YELLOW='\033[0;33m'; COLOR_CYAN='\033[0;36m'
    COLOR_RESET='\033[0m'
else
    COLOR_RED='' COLOR_GREEN='' COLOR_YELLOW=''
    COLOR_CYAN='' COLOR_RESET=''
fi

# ── Stdin defaults ─────────────────────────────────────
STDIN_TIMEOUT_MS=2000
```


### 2.2 — `tests/lib/tap.sh`

TAP v13 protocol output and test counting.

```bash
#!/usr/bin/env bash
# tests/lib/tap.sh — TAP v13 output and counters

_TAP_PLAN=0; _TAP_TEST_NUM=0; _TAP_OK=0; _TAP_NOT_OK=0
_TAP_SKIP=0; _TAP_TODO=0; _TAP_BAIL_OUT_ISSUED=false

tap_plan() {
    _TAP_PLAN="$1"
    echo "1..${_TAP_PLAN}"
}

tap_ok() {
    local description="$1"
    (( _TAP_TEST_NUM++ )); (( _TAP_OK++ ))
    echo "ok ${_TAP_TEST_NUM} - ${description}"
}

tap_not_ok() {
    local description="$1"
    local diagnostic="${2:-}"
    (( _TAP_TEST_NUM++ )); (( _TAP_NOT_OK++ ))
    echo "not ok ${_TAP_TEST_NUM} - ${description}"
    if [[ -n "$diagnostic" ]]; then
        echo "  ---"
        echo "  message: '${diagnostic}'"
        echo "  severity: fail"
        echo "  ..."
    fi
}

tap_skip() {
    local description="$1" reason="${2:-}"
    (( _TAP_TEST_NUM++ )); (( _TAP_SKIP++ ))
    echo "ok ${_TAP_TEST_NUM} - ${description} # SKIP ${reason}"
}

tap_todo() {
    local description="$1" reason="${2:-}"
    (( _TAP_TEST_NUM++ )); (( _TAP_TODO++ ))
    echo "not ok ${_TAP_TEST_NUM} - ${description} # TODO ${reason}"
}

tap_bail_out() {
    local reason="${1:-}"
    _TAP_BAIL_OUT_ISSUED=true
    echo "Bail out!  ${reason}"
}

tap_diagnostic() { echo "# $*"; }

tap_summary() {
    local total=$(( _TAP_OK + _TAP_NOT_OK + _TAP_SKIP ))
    echo ""
    tap_diagnostic "Tests run: ${total}, Passed: ${_TAP_OK}, Failed: ${_TAP_NOT_OK}, Skipped: ${_TAP_SKIP}"
    if [[ "$_TAP_PLAN" -gt 0 && "$total" -ne "$_TAP_PLAN" ]]; then
        tap_diagnostic "WARNING: planned ${_TAP_PLAN} but ran ${total}"
    fi
    [[ "$_TAP_NOT_OK" -gt 0 ]] && return 1
    return 0
}
```


### 2.3 — `tests/lib/crlf.sh`

CRLF detection and transparent stripping.

```bash
#!/usr/bin/env bash
# tests/lib/crlf.sh — CRLF detection and remediation

# crlf_check FILE → returns 0 if CRLF present, 1 if clean, 2 if error
crlf_check() {
    local file="$1"
    [[ ! -f "$file" ]] && return 2
    # Primary: grep -cP for \r\n
    if grep -qP '\r\n' "$file" 2>/dev/null; then
        return 0
    fi
    # Fallback: compare file with \r-stripped version
    if tr -d '\r' < "$file" | cmp -s - "$file"; then
        return 1   # identical = no CRLF
    else
        return 0   # differs = has CRLF
    fi
}

# crlf_strip FILE → outputs CRLF-free version to stdout (does NOT modify original)
crlf_strip() { tr -d '\r' < "$1"; }

# crlf_prepare SRC DEST → copies SRC to DEST, stripping \r if present.
# Sets CRLF_WAS_FIXED=1 if CRLF was stripped.
CRLF_WAS_FIXED=0
crlf_prepare() {
    local src="$1" dest="$2"
    CRLF_WAS_FIXED=0
    if crlf_check "$src"; then
        crlf_strip "$src" > "$dest"
        CRLF_WAS_FIXED=1
    else
        cp "$src" "$dest"
    fi
    chmod +x "$dest"
}

# crlf_aware_source FILE → sources a bash script after stripping \r.
# Critical for scripts that set aliases/variables (can't just subprocess).
crlf_aware_source() {
    local file="$1"
    local cleaned
    cleaned="$(crlf_strip "$file")"
    eval "$cleaned"
}
```

**Why three layers?**
1. `crlf_check` — detection for audit mode and conditional logic
2. `crlf_prepare` — used by `sandbox_stage` when copying scripts into sandbox
3. `crlf_strip` — used by `run_script` as a safety net if a staged file still has CRLF

The original repo files are NEVER modified. CRLF is stripped only in the sandbox copy.


### 2.4 — `tests/lib/sandbox.sh`

Isolated temp-directory lifecycle management.

```bash
#!/usr/bin/env bash
# tests/lib/sandbox.sh — Sandboxed test execution environment

_SANDBOX_DIR=""
_SANDBOX_PREV_DIR=""

# sandbox_new [LABEL] → creates fresh temp dir, cd's into it
sandbox_new() {
    local label="${1:-test}"
    _SANDBOX_PREV_DIR="$(pwd)"
    _SANDBOX_DIR="$(mktemp -d "${SANDBOX_BASE}/${label}.XXXXXX")"
    cd "$_SANDBOX_DIR" || { echo "FATAL: cannot cd $_SANDBOX_DIR" >&2; return 1; }
}

# sandbox_cleanup → returns to original dir, removes sandbox.
# Safe to call multiple times. Force-removes even if script did chmod 000.
sandbox_cleanup() {
    [[ -n "$_SANDBOX_PREV_DIR" ]] && cd "$_SANDBOX_PREV_DIR" 2>/dev/null || cd /
    if [[ -n "$_SANDBOX_DIR" && -d "$_SANDBOX_DIR" ]]; then
        chmod -R u+rwX "$_SANDBOX_DIR" 2>/dev/null
        rm -rf "$_SANDBOX_DIR"
    fi
    _SANDBOX_DIR=""; _SANDBOX_PREV_DIR=""
}

# sandbox_stage FILE... → copies exercise script(s) into sandbox, stripping CRLF
sandbox_stage() {
    local f
    for f in "$@"; do
        crlf_prepare "$f" "${_SANDBOX_DIR}/$(basename "$f")"
    done
}

# sandbox_mkfile NAME [CONTENT] → creates file in sandbox
sandbox_mkfile() { echo "${2:-}" > "${_SANDBOX_DIR}/$1"; }

# sandbox_mkdir NAME → creates directory in sandbox
sandbox_mkdir() { mkdir -p "${_SANDBOX_DIR}/$1"; }

# sandbox_path → prints sandbox absolute path
sandbox_path() { echo "$_SANDBOX_DIR"; }

# sandbox_snapshot → sorted listing of all files/dirs (for before/after comparison)
sandbox_snapshot() { (cd "$_SANDBOX_DIR" && find . -mindepth 1 | LC_ALL=C sort); }
```

**Key design decisions:**
- `chmod -R u+rwX` before `rm -rf` in cleanup: handles scripts like `8-James_Bond` that do `chmod 007 hello`, which would make the file undeletable without restoring permissions first
- `_SANDBOX_PREV_DIR` saved before `cd`: ensures we always return to the right place even if the test script did `cd` itself
- `SANDBOX_BASE` configurable: can be pointed at tmpfs/ramdisk for speed


### 2.5 — `tests/lib/script_runner.sh`

CRLF-aware, timeout-protected script execution.

```bash
#!/usr/bin/env bash
# tests/lib/script_runner.sh — Execute scripts safely with timeout and CRLF handling

# run_script SCRIPT [ARGS...]
#
# Executes SCRIPT in the current sandbox with CRLF stripping and timeout.
# Sets these variables in caller scope:
#   RUN_STDOUT      captured stdout
#   RUN_STDERR      captured stderr
#   RUN_EXIT_CODE   exit status (0-255, 124=timeout)
#   RUN_TIMED_OUT   "true" if killed by timeout
#   RUN_CRLF_FIXED  "true" if CRLF was stripped
#
# Returns 0 always (check RUN_EXIT_CODE for script success).
run_script() {
    local script="$1"; shift; local args=("$@")

    # Resolve script path: prefer sandbox copy, fallback to absolute
    local script_path
    if [[ -n "${_SANDBOX_DIR:-}" && -f "${_SANDBOX_DIR}/$(basename "$script")" ]]; then
        script_path="${_SANDBOX_DIR}/$(basename "$script")"
    elif [[ -f "$script" ]]; then
        script_path="$script"
    else
        RUN_STDOUT=""; RUN_STDERR="Script not found: $script"
        RUN_EXIT_CODE=127; RUN_TIMED_OUT="false"; RUN_CRLF_FIXED="false"
        return 0
    fi

    # CRLF: create clean copy if needed
    local exec_path="$script_path"
    RUN_CRLF_FIXED="false"
    if crlf_check "$script_path"; then
        local clean_copy="${_SANDBOX_DIR:-/tmp}/._clean_$(basename "$script_path")"
        crlf_strip "$script_path" > "$clean_copy"
        chmod +x "$clean_copy"
        exec_path="$clean_copy"
        RUN_CRLF_FIXED="true"
    fi

    # Detect interpreter from shebang
    local shebang interpreter=""
    shebang="$(head -1 "$exec_path")"
    case "$shebang" in
        *ruby*)    interpreter="ruby" ;;
        *python3*) interpreter="python3" ;;
        *python*)  interpreter="python3" ;;
        *)         interpreter="bash" ;;
    esac

    local timeout_s=$(( TEST_TIMEOUT_MS / 1000 ))
    local stdout_file stderr_file
    stdout_file="$(mktemp)"; stderr_file="$(mktemp)"

    RUN_TIMED_OUT="false"
    if [[ "$interpreter" == "bash" ]]; then
        timeout "${timeout_s}s" bash "$exec_path" "${args[@]}" \
            > "$stdout_file" 2> "$stderr_file"
    else
        timeout "${timeout_s}s" "$interpreter" "$exec_path" "${args[@]}" \
            > "$stdout_file" 2> "$stderr_file"
    fi
    RUN_EXIT_CODE=$?
    [[ "$RUN_EXIT_CODE" -eq 124 ]] && RUN_TIMED_OUT="true"

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(cat "$stderr_file")"
    rm -f "$stdout_file" "$stderr_file"

    # Clean up CRLF-stripped copy
    [[ "$RUN_CRLF_FIXED" == "true" && -f "$exec_path" ]] && rm -f "$exec_path"
    return 0
}

# run_script_with_stdin SCRIPT STDIN_DATA [ARGS...]
# Pipes STDIN_DATA into the script. Uses STDIN_TIMEOUT_MS.
run_script_with_stdin() {
    local script="$1" stdin_data="$2"; shift 2; local args=("$@")

    local script_path
    if [[ -n "${_SANDBOX_DIR:-}" && -f "${_SANDBOX_DIR}/$(basename "$script")" ]]; then
        script_path="${_SANDBOX_DIR}/$(basename "$script")"
    else
        script_path="$script"
    fi

    local exec_path="$script_path"
    RUN_CRLF_FIXED="false"
    if crlf_check "$script_path"; then
        local clean_copy="${_SANDBOX_DIR:-/tmp}/._clean_$(basename "$script_path")"
        crlf_strip "$script_path" > "$clean_copy"
        chmod +x "$clean_copy"
        exec_path="$clean_copy"
        RUN_CRLF_FIXED="true"
    fi

    local shebang interpreter=""
    shebang="$(head -1 "$exec_path")"
    case "$shebang" in
        *ruby*) interpreter="ruby" ;; *python*) interpreter="python3" ;; *) interpreter="bash" ;;
    esac

    local timeout_s=$(( STDIN_TIMEOUT_MS / 1000 ))
    local stdout_file stderr_file
    stdout_file="$(mktemp)"; stderr_file="$(mktemp)"

    RUN_TIMED_OUT="false"
    if [[ "$interpreter" == "bash" ]]; then
        printf '%b' "$stdin_data" | timeout "${timeout_s}s" bash "$exec_path" "${args[@]}" \
            > "$stdout_file" 2> "$stderr_file"
    else
        printf '%b' "$stdin_data" | timeout "${timeout_s}s" "$interpreter" "$exec_path" "${args[@]}" \
            > "$stdout_file" 2> "$stderr_file"
    fi
    RUN_EXIT_CODE=$?
    [[ "$RUN_EXIT_CODE" -eq 124 ]] && RUN_TIMED_OUT="true"

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(cat "$stderr_file")"
    rm -f "$stdout_file" "$stderr_file"
    [[ "$RUN_CRLF_FIXED" == "true" && -f "$exec_path" ]] && rm -f "$exec_path"
    return 0
}

# run_script_sourced SCRIPT
# Sources (evaluates inline) a bash script in current shell.
# Used for scripts that set variables/aliases. CANNOT be used for infinite loops.
# Sets: SOURCE_EXIT_CODE, SOURCE_CRLF_FIXED
run_script_sourced() {
    local script="$1"
    local script_path
    if [[ -n "${_SANDBOX_DIR:-}" && -f "${_SANDBOX_DIR}/$(basename "$script")" ]]; then
        script_path="${_SANDBOX_DIR}/$(basename "$script")"
    else
        script_path="$script"
    fi

    SOURCE_CRLF_FIXED="false"
    if crlf_check "$script_path"; then
        SOURCE_CRLF_FIXED="true"
        local cleaned
        cleaned="$(crlf_strip "$script_path" | sed '1{/^#!/d}')"
        eval "$cleaned"
        SOURCE_EXIT_CODE=$?
    else
        local content
        content="$(sed '1{/^#!/d}' "$script_path")"
        eval "$content"
        SOURCE_EXIT_CODE=$?
    fi
}
```

**Three execution modes:**
| Mode | When to use | How it runs |
|------|------------|------------|
| `run_script` | Normal scripts (90% of cases) | `timeout N bash script.sh` in subprocess |
| `run_script_with_stdin` | Pipe scripts (`sort\|uniq`, `rev`, `tr`) | `echo "data" \| timeout N bash script.sh` |
| `run_script_sourced` | Variable/alias setters (`BETTY="Holberton"`) | `eval "$(crlf_strip script.sh)"` in current shell |


### 2.6 — `tests/lib/assert.sh`

17 assertion functions. Each calls `tap_ok` or `tap_not_ok` exactly once.

```bash
#!/usr/bin/env bash
# tests/lib/assert.sh — Test assertion functions

# ── Output assertions (check RUN_STDOUT / RUN_EXIT_CODE) ──

assert_exit_code() {
    local expected="$1" desc="$2"
    if [[ "${RUN_EXIT_CODE}" -eq "$expected" ]]; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "expected exit $expected, got ${RUN_EXIT_CODE}"
    fi
}

assert_stdout_equals() {
    local expected="$1" desc="$2"
    local actual
    actual="$(printf '%s' "$RUN_STDOUT" | sed '/^$/d')"
    expected="$(printf '%s' "$expected" | sed '/^$/d')"
    if [[ "$actual" == "$expected" ]]; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "stdout mismatch"
        diff <(echo "$expected") <(echo "$actual") | head -5 | while IFS= read -r line; do
            tap_diagnostic "  $line"
        done
    fi
}

assert_stdout_contains() {
    local substring="$1" desc="$2"
    if printf '%s' "$RUN_STDOUT" | grep -qF "$substring"; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "stdout does not contain '$substring'"
    fi
}

assert_stdout_matches() {
    local regex="$1" desc="$2"
    if printf '%s' "$RUN_STDOUT" | grep -qE "$regex"; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "stdout does not match regex /$regex/"
    fi
}

assert_stdout_line_count() {
    local expected="$1" desc="$2"
    local actual
    actual="$(printf '%s\n' "$RUN_STDOUT" | wc -l | tr -d ' ')"
    if [[ "$actual" -eq "$expected" ]]; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "expected $expected lines, got $actual"
    fi
}

assert_not_timed_out() {
    local desc="$1"
    if [[ "$RUN_TIMED_OUT" != "true" ]]; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "script timed out after ${TEST_TIMEOUT_MS}ms"
    fi
}

# ── Side-effect assertions (filesystem in sandbox) ──

assert_file_exists() {
    local path="$1" desc="$2"
    [[ -e "$path" ]] && tap_ok "$desc" || tap_not_ok "$desc" "file missing: $path"
}

assert_file_not_exists() {
    local path="$1" desc="$2"
    [[ ! -e "$path" ]] && tap_ok "$desc" || tap_not_ok "$desc" "file should not exist: $path"
}

assert_dir_exists() {
    local path="$1" desc="$2"
    [[ -d "$path" ]] && tap_ok "$desc" || tap_not_ok "$desc" "dir missing: $path"
}

assert_symlink() {
    local target="$1" link="$2" desc="$3"
    if [[ -L "$link" ]]; then
        local actual
        actual="$(readlink "$link")"
        [[ "$actual" == "$target" ]] && tap_ok "$desc" \
            || tap_not_ok "$desc" "symlink target: $actual (expected $target)"
    else
        tap_not_ok "$desc" "$link is not a symlink"
    fi
}

assert_permissions() {
    local expected="$1" path="$2" desc="$3"
    local actual
    actual="$(stat -c '%a' "$path" 2>/dev/null || stat -f '%Lp' "$path" 2>/dev/null)"
    [[ "$actual" == "$expected" ]] && tap_ok "$desc" \
        || tap_not_ok "$desc" "perms on $path: $actual (expected $expected)"
}

assert_file_contains() {
    local path="$1" substring="$2" desc="$3"
    if [[ -f "$path" ]] && grep -qF "$substring" "$path"; then
        tap_ok "$desc"
    else
        tap_not_ok "$desc" "$path does not contain '$substring'"
    fi
}

# ── Idempotency assertion ──
# Runs SCRIPT twice in same sandbox. Compares exit code, stdout, and filesystem.
# Counts as ONE test point.
assert_idempotent() {
    local script="$1"; shift; local desc="idempotent: $(basename "$script")"; local args=("$@")

    local snap_before snap_mid snap_after
    snap_before="$(sandbox_snapshot)"

    run_script "$script" "${args[@]}"
    local exit1="$RUN_EXIT_CODE" stdout1="$RUN_STDOUT"
    snap_mid="$(sandbox_snapshot)"

    run_script "$script" "${args[@]}"
    local exit2="$RUN_EXIT_CODE" stdout2="$RUN_STDOUT"
    snap_after="$(sandbox_snapshot)"

    if [[ "$exit1" -ne "$exit2" ]]; then
        tap_not_ok "$desc" "exit codes differ: run1=$exit1 run2=$exit2"
    elif [[ "$stdout1" != "$stdout2" ]]; then
        tap_not_ok "$desc" "stdout differs between runs"
    elif [[ "$snap_mid" != "$snap_after" ]]; then
        tap_not_ok "$desc" "filesystem changed on second run"
        diff <(echo "$snap_mid") <(echo "$snap_after") | head -5 | while IFS= read -r line; do
            tap_diagnostic "  $line"
        done
    else
        tap_ok "$desc"
    fi
}

# ── CRLF assertion ──
assert_crlf_detected() {
    local script="$1" desc="$2"
    if crlf_check "$script"; then
        tap_ok "$desc (CRLF present)"
    else
        tap_not_ok "$desc" "expected CRLF in $script but none found"
    fi
}

skip_test() { tap_skip "$1" "$2"; }
todo_test() { tap_todo "$1" "$2"; }
```


### 2.7 — `tests/lib/preconditions.sh`

Helpers to set up the exact filesystem state that scripts expect.

```bash
#!/usr/bin/env bash
# tests/lib/preconditions.sh — Set up script prerequisites

# Many 0x01 scripts expect a file called "hello" in cwd.
precond_hello_file() {
    sandbox_mkfile "hello" "Hello, World!"
}

# 0x01/10-mirror_permissions expects "olleh" with known perms.
precond_olleh_file() {
    sandbox_mkfile "olleh" "olleh file"
    chmod 644 "$(sandbox_path)/olleh"
}

# 0x00/14-copy_html and 0x00/15-lets_move need .html files.
precond_html_files() {
    sandbox_mkfile "index.html" "<html>index</html>"
    sandbox_mkfile "about.html" "<html>about</html>"
    sandbox_mkfile "contact.html" "<html>contact</html>"
}

# 0x00/16-clean_emacs needs *~ backup files.
precond_emacs_backups() {
    sandbox_mkfile "file1.txt~" "backup"
    sandbox_mkfile "file2.txt~" "backup"
    sandbox_mkfile "file1.txt" "real"
}

# Scripts reading /etc/passwd get a stub (used via file override in sandbox).
precond_passwd_stub() {
    local dest="${1:-$(sandbox_path)/etc/passwd}"
    mkdir -p "$(dirname "$dest")"
    cat > "$dest" << 'PASSWD'
root:x:0:0:root:/root:/bin/bash
daemon:x:1:1:daemon:/usr/sbin:/usr/sbin/nologin
betty:x:1000:1000:Betty Holberton:/home/betty:/bin/bash
guillaume:x:1001:1001:Guillaume Salva:/home/guillaume:/bin/bash
PASSWD
}

# 0x04/103-dig_the-data needs apache log file.
precond_apache_log() {
    local dest="${1:-$(sandbox_path)/apache-access.log}"
    cat > "$dest" << 'LOG'
192.168.1.1 - - [01/Jan/2024:00:00:01 +0000] "GET /index.html HTTP/1.1" 200 1234
10.0.0.1 - - [01/Jan/2024:00:00:02 +0000] "POST /api HTTP/1.1" 404 567
192.168.1.1 - - [01/Jan/2024:00:00:03 +0000] "GET /style.css HTTP/1.1" 200 890
LOG
}

# 0x06 regex Ruby scripts need a controlled test string.
precond_ruby_test_strings() {
    # Populates variables for Ruby regex test cases
    RUBY_MATCH_STR="Hello Holberton World"
    RUBY_NOMATCH_STR="Hello World"
    RUBY_UPPER_STR="Hello World HOLBERTON"
}

# Generic: create N files with prefix in sandbox.
precond_files() {
    local count="$1" prefix="${2:-file}"
    local i
    for (( i=1; i<=count; i++ )); do
        touch "$(sandbox_path)/${prefix}${i}"
    done
}
```

### 2.8 — `tests/lib/env_utils.sh`

```bash
#!/usr/bin/env bash
# tests/lib/env_utils.sh — Environment variable management

# Known env var requirements: maps script basename to safe test values.
declare -A SCRIPT_ENV_VARS=(
    ["8-true_knowledge"]="TRUEKNOWLEDGE=64"
    ["9-divide_and_rule"]="POWER=100 DIVIDE=5"
    ["10-love_exponent_breath"]="LOVE=3 BREATH=2"
    ["11-binary_to_decimal"]="BINARY=1010"
    ["13-print_float"]="NUM=3.14159"
    ["14-decimal_to_hexadecimal"]="DECIMAL=255"
    ["102-water_and_stir"]="WATER=water STIR=stir"
)

# setup_script_env SCRIPT_NAME → exports the env vars needed by a script.
setup_script_env() {
    local script_name
    script_name="$(basename "$1")"
    local env_spec="${SCRIPT_ENV_VARS[$script_name]:-}"
    [[ -n "$env_spec" ]] && eval "export $env_spec"
}

# save_env VAR... / restore_env → snapshot and restore env vars
declare -A _ENV_SAVED
save_env() {
    local var
    for var in "$@"; do _ENV_SAVED["$var"]="${!var:-}"; done
}
restore_env() {
    local var
    for var in "${!_ENV_SAVED[@]}"; do
        if [[ -n "${_ENV_SAVED[$var]}" ]]; then
            export "$var"="${_ENV_SAVED[$var]}"
        else
            unset "$var"
        fi
    done
    _ENV_SAVED=()
}
```

**Env var strategy summary:** Tests use inline `VAR=val run_script ...` syntax, which only affects the subprocess. The `SCRIPT_ENV_VARS` map provides a lookup table so tests can call `setup_script_env` instead of hardcoding values. The `save_env`/`restore_env` pair is for tests that must pollute the runner's environment (rare — only for `run_script_sourced` cases).



## 3. PER-CATEGORY TEST STRUCTURE

### 3.1 — Suite file template (applies to ALL suites)

Every test suite follows this exact structure:

```bash
#!/usr/bin/env bash
# tests/suites/test_0xNN_topic.sh
set -euo pipefail

SUITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SUITE_DIR/../.." && pwd)"
source "${REPO_ROOT}/tests/config.sh"
source "${LIB_DIR}/tap.sh"
source "${LIB_DIR}/crlf.sh"
source "${LIB_DIR}/sandbox.sh"
source "${LIB_DIR}/script_runner.sh"
source "${LIB_DIR}/assert.sh"
source "${LIB_DIR}/preconditions.sh"
source "${LIB_DIR}/env_utils.sh"

TOPIC_DIR="${REPO_ROOT}/0xNN-topic_name"

tap_plan 25   # total assertion count across all test_ functions

test_0_script_name() {
    sandbox_new "0xNN-0"
    sandbox_stage "${TOPIC_DIR}/0-script_name"
    # ... assertions ...
    sandbox_cleanup
}

run_suite() {
    local fn
    for fn in $(declare -F | awk '{print $3}' | grep '^test_' | LC_ALL=C sort); do
        ( trap 'sandbox_cleanup 2>/dev/null' EXIT; "$fn" )
    done
}

[[ "${1:-}" == "--run" ]] && { run_suite; tap_summary; }
```

Rules:
1. Every test_ function MUST call sandbox_new first and sandbox_cleanup last
2. The trap ensures cleanup even on assertion failure
3. Tests run in subshells so variable pollution does not leak
4. tap_plan N must exactly match total assertion calls

### 3.2 — test_0x00_shell_basics.sh — Representative tests

```bash
TOPIC_DIR="${REPO_ROOT}/0x00-shell_basics"
tap_plan 32

# 0-current_working_directory: pwd — pure output
test_0_current_working_directory() {
    sandbox_new "0x00-0"
    sandbox_stage "${TOPIC_DIR}/0-current_working_directory"
    run_script "0-current_working_directory"
    assert_not_timed_out "0-pwd: completes"
    assert_exit_code 0 "0-pwd: exit 0"
    assert_stdout_matches "^/" "0-pwd: output is absolute path"
    sandbox_cleanup
}

# 6-firstdirectory: mkdir /tmp/holberton — KNOWN BUG: no -p
test_6_firstdirectory() {
    sandbox_new "0x00-6"
    sandbox_stage "${TOPIC_DIR}/6-firstdirectory"
    run_script "6-firstdirectory"
    if [[ "$RUN_EXIT_CODE" -eq 0 ]]; then
        assert_dir_exists "/tmp/holberton" "6-mkdir: creates /tmp/holberton"
        rmdir /tmp/holberton 2>/dev/null
    else
        tap_not_ok "6-mkdir: creates /tmp/holberton" "exit $RUN_EXIT_CODE"
    fi
    # Document idempotency bug
    run_script "6-firstdirectory"
    [[ "$RUN_EXIT_CODE" -ne 0 ]] && tap_ok "6-mkdir: KNOWN BUG — fails on re-run" \
        || tap_not_ok "6-mkdir: idempotency check" "expected failure"
    rmdir /tmp/holberton 2>/dev/null || true
    sandbox_cleanup
}

# 13-symbolic_link: ln -s /bin/ls __ls__ — KNOWN BUG: no -f
test_13_symbolic_link() {
    sandbox_new "0x0new3"
    sandbox_stage "${TOPIC_DIR}/13-symbolic_link"
    run_script "13-symbolic_link"
    assert_exit_code 0 "13-ln: exit 0"
    assert_symlink "/bin/ls" "$(sandbox_path)/__ls__" "13-ln: __ls__ -> /bin/ls"
    run_script "13-symbolic_link"
    [[ "$RUN_EXIT_CODE" -ne 0 ]] && tap_ok "13-ln: KNOWN BUG — fails on re-run" \
        || tap_not_ok "13-ln: idempotency" "should fail"
    sandbox_cleanup
}

# 16-clean_emacs: rm *~ — CWD-dependent glob
test_16_clean_emacs() {
    sandbox_new "0x0new6"
    sandbox_stage "${TOPIC_DIR}/16-clean_emacs"
    precond_emacs_backups
    run_script "16-clean_emacs"
    assert_exit_code 0 "16-rm_backup: exit 0"
    assert_file_not_exists "$(sandbox_path)/file1.txt~" "16-rm_backup: removes backup"
    assert_file_exists "$(sandbox_path)/file1.txt" "16-rm_backup: keeps real file"
    sandbox_cleanup
}

# 17-tree: mkdir -p welcome/to/holberton — IDEMPOTENT
test_17_tree() {
    sandbox_new "0x0new7"
    sandbox_stage "${TOPIC_DIR}/17-tree"
    run_script "17-tree"
    assert_exit_code 0 "17-mkdir_p: exit 0"
    assert_dir_exists "$(sandbox_path)/welcome/to/holberton" "17-mkdir_p: nested dirs"
    assert_idempotent "17-tree"
    sandbox_cleanup
}
```

### 3.3 — test_0x01_shell_permissions.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x01-shell_permissions"
tap_plan 25

# Scripts requiring root are SKIPped
test_0_iam_betty()    { skip_test "0-betty: requires betty user" "needs root"; }
test_3_new_owner()    { skip_test "3-chown: chown requires root" "needs root"; }
test_14_change_owner_and_group() {
    skip_test "14-chown_R: recursive chown — DANGEROUS + needs root" "dangerous + root"
}

# 8-James_Bond: chmod 007 hello
test_8_james_bond() {
    sandbox_new "0x01-8"
    sandbox_stage "${TOPIC_DIR}/8-James_Bond"
    precond_hello_file
    chmod 644 "$(sandbox_path)/hello"
    run_script "8-James_Bond"
    assert_exit_code 0 "8-chmod007: exit 0"
    assert_permissions "007" "$(sandbox_path)/hello" "8-chmod007: sets 007"
    sandbox_cleanup
}

# 10-mirror_permissions: chmod --reference=olleh hello
test_10_mirror_permissions() {
    sandbox_new "0x01-10"
    sandbox_stage "${TOPIC_DIR}/10-mirror_permissions"
    precond_hello_file
    precond_olleh_file
    chmod 750 "$(sandbox_path)/olleh"
    run_script "10-mirror_permissions"
    assert_exit_code 0 "10-mirror: exit 0"
    assert_permissions "750" "$(sandbox_path)/hello" "10-mirror: matches olleh"
    sandbox_cleanup
}

# 101-man_holberton: NOT a script — a man page file
test_101_man_holberton() {
    sandbox_new "0x01-101"
    sandbox_stage "${TOPIC_DIR}/101-man_holberton"
    assert_file_contains "$(sandbox_path)/101-man_holberton" ".TH" "101-man: has .TH"
    assert_file_contains "$(sandbox_path)/101-man_holberton" "holberton" "101-man: holberton"
    sandbox_cleanup
}
```


### 3.4 — test_0x02_shell_redirections.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x02-shell_redirections"
tap_plan 35

# 13-unique: sort | uniq -u — STDIN-READING
test_13_unique() {
    sandbox_new "0x02-13"
    sandbox_stage "${TOPIC_DIR}/13-unique"
    run_script_with_stdin "13-unique" "hello\nworld\nhello\nfoo\nbar\nfoo"
    assert_not_timed_out "13-unique: completes"
    assert_exit_code 0 "13-unique: exit 0"
    assert_stdout_contains "world" "13-unique: world is unique"
    assert_stdout_contains "bar" "13-unique: bar is unique"
    sandbox_cleanup
}

# 21-reverse: rev — STDIN-READING
test_21_reverse() {
    sandbox_new "0x02-21"
    sandbox_stage "${TOPIC_DIR}/21-reverse"
    run_script_with_stdin "21-reverse" "hello world"
    assert_stdout_equals "dlrow olleh" "21-rev: reverses input"
    sandbox_cleanup
}

# 9-duplicate_last_line: tail -1 iacta >> iacta — NOT idempotent
test_9_duplicate_last_line() {
    sandbox_new "0x02-9"
    sandbox_stage "${TOPIC_DIR}/9-duplicate_last_line"
    printf 'line1\nline2\nline3\n' > "$(sandbox_path)/iacta"
    run_script "9-duplicate_last_line"
    assert_exit_code 0 "9-dup: exit 0"
    local count
    count="$(wc -l < "$(sandbox_path)/iacta" | tr -d ' ')"
    [[ "$count" -eq 4 ]] && tap_ok "9-dup: 4 lines after run" \
        || tap_not_ok "9-dup: count" "expected 4 got $count"
    # KNOWN BUG: grows on each run
    run_script "9-duplicate_last_line"
    count="$(wc -l < "$(sandbox_path)/iacta" | tr -d ' ')"
    [[ "$count" -gt 4 ]] && tap_ok "9-dup: KNOWN BUG — grows ($count lines)" \
        || tap_not_ok "9-dup: idempotency" "unexpected"
    sandbox_cleanup
}

# 22-users_and_homes: cat /etc/passwd | sort -k1 | cut -d : -f1,6
# Reads hardcoded /etc/passwd. Safe (read-only). Test FORMAT not exact content.
test_22_users_and_homes() {
    sandbox_new "0x02-22"
    sandbox_stage "${TOPIC_DIR}/22-users_and_homes"
    run_script "22-users_and_homes"
    assert_not_timed_out "22-passwd: completes"
    assert_stdout_contains "root" "22-passwd: contains root"
    sandbox_cleanup
}
```

### 3.5 — test_0x03_shell_variables.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x03-shell_variables_expansions"
tap_plan 30

# 0-alias: alias ls="rm *" — DANGEROUS if sourced
# Strategy: run in subprocess, check alias definition. NEVER source in our shell.
test_0_alias() {
    sandbox_new "0x03-0"
    sandbox_stage "${TOPIC_DIR}/0-alias"
    local result
    result="$(bash -c 'source <(tr -d "\r" < "'"$(sandbox_path)/0-alias"'"); alias ls' 2>&1)" || true
    RUN_STDOUT="$result"; RUN_EXIT_CODE=0
    assert_stdout_contains "rm" "0-alias: defines alias containing rm"
    tap_diagnostic "0-alias: WARNING — alias turns ls into rm *"
    sandbox_cleanup
}

# 8-true_knowledge: echo $(( 128 + $TRUEKNOWLEDGE )) — ENV VAR DEPENDENT
test_8_true_knowledge() {
    sandbox_new "0x03-8"
    sandbox_stage "${TOPIC_DIR}/8-true_knowledge"
    TRUEKNOWLEDGE=64 run_script "8-true_knowledge"
    assert_stdout_equals "192" "8-tk: 128+64=192"
    TRUEKNOWLEDGE=0 run_script "8-true_knowledge"
    assert_stdout_equals "128" "8-tk: 128+0=128"
    sandbox_cleanup
}

# 9-divide_and_rule: echo $(( $POWER / $DIVIDE )) — KNOWN BUG: DIVIDE=0
test_9_divide_and_rule() {
    sandbox_new "0x03-9"
    sandbox_stage "${TOPIC_DIR}/9-divide_and_rule"
    POWER=100 DIVIDE=5 run_script "9-divide"
    assert_exit_code 0 "9-div: exit 0"
    assert_stdout_equals "20" "9-div: 100/5=20"
    # KNOWN BUG: division by zero
    POWER=100 DIVIDE=0 run_script "9-divide"
    [[ "$RUN_EXIT_CODE" -ne 0 ]] && tap_ok "9-div: KNOWN BUG — div by zero" \
        || tap_not_ok "9-div: div-by-zero" "expected failure"
    sandbox_cleanup
}

# 100-rot13: tr ... — STDIN-READING, round-trip testable
test_100_rot13() {
    sandbox_new "0x03-100"
    sandbox_stage "${TOPIC_DIR}/100-rot13"
    run_script_with_stdin "100-rot13" "Hello World"
    assert_stdout_equals "Uryyb Jbeyq" "100-rot13: encodes"
    run_script_with_stdin "100-rot13" "Uryyb Jbeyq"
    assert_stdout_equals "Hello World" "100-rot13: round-trip"
    sandbox_cleanup
}

# 6-create_local_variable: BETTY="Holberton" — sourced check
test_6_create_local_variable() {
    sandbox_new "0x03-6"
    sandbox_stage "${TOPIC_DIR}/6-create_local_variable"
    local result
    result="$(bash -c 'source <(tr -d "\r" < "'"$(sandbox_path)/6-create_local_variable"'"); echo "[$BETTY]"' 2>&1)"
    RUN_STDOUT="$result"
    assert_stdout_equals "[Holberton]" "6-local: BETTY=Holberton"
    sandbox_cleanup
}
```


### 3.6 — test_0x04_loops.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x04-loops_conditions_and_parsing"
tap_plan 28

# 1-for_holberton_school: prints "Holberton School" 10 times
test_1_for_holberton_school() {
    sandbox_new "0x04-1"
    sandbox_stage "${TOPIC_DIR}/1-for_holberton_school"
    run_script "1-for_holberton_school"
    assert_exit_code 0 "1-for: exit 0"
    assert_stdout_line_count 10 "1-for: 10 lines"
    local bad
    bad="$(echo "$RUN_STDOUT" | grep -cv 'Holberton School' || true)"
    [[ "$bad" -eq 0 ]] && tap_ok "1-for: all lines correct" \
        || tap_not_ok "1-for: content" "$bad bad lines"
    sandbox_cleanup
}

# 10-fizzbuzz: standard FizzBuzz 1-100
test_10_fizzbuzz() {
    sandbox_new "0x04-10"
    sandbox_stage "${TOPIC_DIR}/10-fizzbuzz"
    run_script "10-fizzbuzz"
    assert_exit_code 0 "10-fizz: exit 0"
    assert_stdout_line_count 100 "10-fizz: 100 lines"
    local l1 l3 l5 l15
    l1="$(echo "$RUN_STDOUT" | sed -n '1p')"
    l3="$(echo "$RUN_STDOUT" | sed -n '3p')"
    l5="$(echo "$RUN_STDOUT" | sed -n '5p')"
    l15="$(echo "$RUN_STDOUT" | sed -n '15p')"
    [[ "$l1" == "1" ]] && tap_ok "10-fizz: line1=1" || tap_not_ok "10-fizz: l1" "got $l1"
    [[ "$l3" == "Fizz" ]] && tap_ok "10-fizz: line3=Fizz" || tap_not_ok "10-fizz: l3" "$l3"
    [[ "$l5" == "Buzz" ]] && tap_ok "10-fizz: line5=Buzz" || tap_not_ok "10-fizz: l5" "$l5"
    [[ "$l15" == "FizzBuzz" ]] && tap_ok "10-fizz: line15=FizzBuzz" || tap_not_ok "10-fizz: l15" "$l15"
    sandbox_cleanup
}

# 7-clock: 780 lines (13 hours x 60 minutes + hour headers)
test_7_clock() {
    sandbox_new "0x04-7"
    sandbox_stage "${TOPIC_DIR}/7-clock"
    TEST_TIMEOUT_MS=$CLOCK_TEST_TIMEOUT_MS run_script "7-clock"
    assert_not_timed_out "7-clock: completes"
    assert_stdout_line_count 780 "7-clock: 780 lines"
    local first
    first="$(echo "$RUN_STDOUT" | head -1)"
    [[ "$first" == "Hour: 0" ]] && tap_ok "7-clock: starts Hour: 0" \
        || tap_not_ok "7-clock: first line" "got $first"
    sandbox_cleanup
}

# 8-for_ls: lists cwd, cuts on "-" — CWD-DEPENDENT
test_8_for_ls() {
    sandbox_new "0x04-8"
    sandbox_stage "${TOPIC_DIR}/8-for_ls"
    sandbox_mkfile "hello-world" ""
    sandbox_mkfile "foo-bar" ""
    run_script "8-for_ls"
    assert_stdout_contains "world" "8-for_ls: extracts after -"
    sandbox_cleanup
}

# 9-to_file_or_not_to_file: file tests — CWD-DEPENDENT
test_9_to_file_or_not_to_file() {
    sandbox_new "0x04-9"
    sandbox_stage "${TOPIC_DIR}/9-to_file_or_not_to_file"
    run_script "9-to_file_or_not_to_file"
    assert_stdout_contains "does not exist" "9-ftest: reports missing"
    touch "$(sandbox_path)/holbertonschool"
    run_script "9-to_file_or_not_to_file"
    assert_stdout_contains "empty" "9-ftest: reports empty"
    echo "x" > "$(sandbox_path)/holbertonschool"
    run_script "9-to_file_or_not_to_file"
    assert_stdout_contains "not empty" "9-ftest: reports not empty"
    sandbox_cleanup
}
```

### 3.7 — test_0x05_processes.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x05-processes_and_signals"
tap_plan 18

# 0-what-is-my-pid: echo $$
test_0_what_is_my_pid() {
    sandbox_new "0x05-0"
    sandbox_stage "${TOPIC_DIR}/0-what-is-my-pid"
    run_script "0-what-is-my-pid"
    assert_not_timed_out "0-pid: completes"
    assert_stdout_matches "^[0-9]+$" "0-pid: output is numeric"
    sandbox_cleanup
}

# 4-to_infinity_and_beyond: infinite loop — SHOULD time out
test_4_to_infinity() {
    sandbox_new "0x05-4"
    sandbox_stage "${TOPIC_DIR}/4-to_infinity_and_beyond"
    TEST_TIMEOUT_MS=3000 run_script "4-to_infinity_and_beyond"
    [[ "$RUN_TIMED_OUT" == "true" ]] && tap_ok "4-inf: correctly times out" \
        || tap_not_ok "4-inf: should time out" "exit $RUN_EXIT_CODE"
    assert_stdout_contains "To infinity and beyond" "4-inf: expected output"
    pkill -f "4-to_infinity" 2>/dev/null || true
    sandbox_cleanup
}

# 5-kill_me_now + 4-to_infinity: integration test (kill target)
test_5_kill_me_now() {
    sandbox_new "0x05-5"
    sandbox_stage "${TOPIC_DIR}/5-kill_me_now"
    sandbox_stage "${TOPIC_DIR}/4-to_infinity_and_beyond"
    bash "$(sandbox_path)/4-to_infinity_and_beyond" &
    local target_pid=$!
    sleep 1
    run_script "5-kill_me_now"
    sleep 1
    if ! kill -0 "$target_pid" 2>/dev/null; then
        tap_ok "5-kill: killed target process"
    else
        tap_not_ok "5-kill: target still alive" ""
        kill -9 "$target_pid" 2>/dev/null || true
    fi
    wait "$target_pid" 2>/dev/null || true
    sandbox_cleanup
}

# 101-manage_my_process: writes to /var/run, unbounded /tmp growth
test_101_manage_my_process() {
    skip_test "101-manage: /var/run + unbounded growth" "needs root + dangerous"
}

# 102-zombie.c: C source — compile check only
test_102_zombie_c() {
    sandbox_new "0x05-102"
    sandbox_stage "${TOPIC_DIR}/102-zombie.c"
    if command -v gcc &>/dev/null; then
        if gcc -o "$(sandbox_path)/zombie" "$(sandbox_path)/102-zombie.c" 2>/dev/null; then
            tap_ok "102-zombie: compiles"
        else
            tap_not_ok "102-zombie: compilation failed" ""
        fi
    else
        skip_test "102-zombie: gcc not available" "missing compiler"
    fi
    sandbox_cleanup
}
```

### 3.8 — test_0x06_regex_ruby.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x06-regular_expressions"
tap_plan 18

# 0-simply_match_holberton.rb: ARGV[0].scan(/Holberton/).join
test_0_simply_match() {
    sandbox_new "0x06-0"
    sandbox_stage "${TOPIC_DIR}/0-simply_match_holberton.rb"
    if ! command -v ruby &>/dev/null; then
        skip_test "0-match: ruby not installed" "missing ruby"
        sandbox_cleanup; return
    fi
    run_script "0-simply_match_holberton.rb" "Hello Holberton World"
    assert_stdout_equals "Holberton" "0-match: finds Holberton"
    run_script "0-simply_match_holberton.rb" "Hello World"
    assert_stdout_equals "" "0-match: empty when no match"
    sandbox_cleanup
}

# 7-OMG_WHY_ARE_YOU_SHOUTING.rb: ARGV[0].scan(/[A-Z]/).join
test_7_shouting() {
    sandbox_new "0x06-7"
    sandbox_stage "${TOPIC_DIR}/7-OMG_WHY_ARE_YOU_SHOUTING.rb"
    command -v ruby &>/dev/null || { skip_test "7-shout: no ruby" "missing"; sandbox_cleanup; return; }
    run_script "7-OMG_WHY_ARE_YOU_SHOUTING.rb" "Hello World HOLBERTON"
    assert_stdout_equals "HWHOLBERTON" "7-shout: uppercase letters"
    sandbox_cleanup
}
```

### 3.9 — test_0x0D_puppet.sh — Key patterns

```bash
TOPIC_DIR="${REPO_ROOT}/0x0D-configuration_management"
tap_plan 6

# Puppet manifests: syntax validation only
test_0_create_a_file() {
    sandbox_new "0x0D-0"
    sandbox_stage "${TOPIC_DIR}/0-create_a_file.pp"
    if command -v puppet &>/dev/null; then
        puppet parser validate "$(sandbox_path)/0-create_a_file.pp" 2>/dev/null
        RUN_EXIT_CODE=$?
        assert_exit_code 0 "0-pp: valid puppet syntax"
    else
        skip_test "0-pp: puppet not installed" "missing puppet"
    fi
    assert_file_contains "$(sandbox_path)/0-create_a_file.pp" "/tmp/holberton" "0-pp: targets /tmp/holberton"
    sandbox_cleanup
}
```


---

## 4. RUNNER DESIGN

### tests/run_tests.sh

```bash
#!/usr/bin/env bash
# tests/run_tests.sh — Main test runner
#
# Usage:
#   ./tests/run_tests.sh              # Run all suites
#   ./tests/run_tests.sh 0x00         # Run suites matching prefix
#   ./tests/run_tests.sh --list       # List available suites
#   ./tests/run_tests.sh --parallel   # Run suites concurrently
#   ./tests/run_tests.sh --crlf-check # Audit CRLF only
set -euo pipefail

RUNNER_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$RUNNER_DIR/.." && pwd)"
export REPO_ROOT

source "${RUNNER_DIR}/config.sh"
source "${LIB_DIR}/tap.sh"

# ── Argument parsing ──
FILTER="${1:-}"
MODE="sequential"
case "$FILTER" in
    --list)       MODE="list"; FILTER="" ;;
    --parallel)   MODE="parallel"; FILTER="" ;;
    --crlf-check) MODE="crlf-check"; FILTER="" ;;
    --help|-h)
        echo "Usage: $0 [FILTER] [--list|--parallel|--crlf-check]"
        echo "  FILTER        Run only suites matching prefix (e.g. 0x00)"
        echo "  --list        List available test suites"
        echo "  --parallel    Run suites concurrently"
        echo "  --crlf-check  Audit all scripts for CRLF"
        exit 0 ;;
esac

# ── Suite discovery ──
discover_suites() {
    local suite
    for suite in "${RUNNER_DIR}/suites"/test_*.sh; do
        [[ ! -f "$suite" ]] && continue
        local bn topic
        bn="$(basename "$suite" .sh)"
        topic="$(echo "$bn" | sed 's/test_\(0x[0-9A-Fa-f]*\).*/\1/')"
        if [[ -z "$FILTER" || "$topic" == *"$FILTER"* || "$bn" == *"$FILTER"* ]]; then
            echo "$suite"
        fi
    done
}

# ── CRLF audit mode ──
if [[ "$MODE" == "crlf-check" ]]; then
    echo "=== CRLF Audit ==="
    local total=0 crlf_count=0
    while IFS= read -r -d '' file; do
        (( total++ ))
        if grep -qP '\r\n' "$file" 2>/dev/null; then
            (( crlf_count++ ))
            echo "  CRLF: ${file#$REPO_ROOT/}"
        fi
    done < <(find "$REPO_ROOT" -maxdepth 2 -type f \
        ! -path '*/.git/*' ! -path '*/tests/*' ! -name 'README.md' \
        ! -name '.gitignore' ! -name '*.png' ! -name '*.jpg' ! -name '*.mgc' -print0)
    echo "Total: $total  With CRLF: $crlf_count  Clean: $(( total - crlf_count ))"
    exit 0
fi

# ── List mode ──
if [[ "$MODE" == "list" ]]; then
    echo "Available test suites:"
    discover_suites | while read -r s; do echo "  $(basename "$s" .sh)"; done
    exit 0
fi

# ── Execution ──
mapfile -t SUITES < <(discover_suites)
if [[ ${#SUITES[@]} -eq 0 ]]; then
    echo "No suites match filter: $FILTER"; exit 1
fi

echo "TAP version 13"
tap_diagnostic "Running ${#SUITES[@]} suite(s) | timeout=${TEST_TIMEOUT_MS}ms | crlf=${CRLF_FIX_MODE}"

SUITE_PASS=0; SUITE_FAIL=0

run_one_suite() {
    local suite="$1"
    local name
    name="$(basename "$suite" .sh)"
    tap_diagnostic "--- ${name} ---"
    local output rc
    output="$(bash "$suite" --run 2>&1)" || true
    rc=$?
    echo "$output"
    echo ""
    if [[ $rc -eq 0 ]]; then (( SUITE_PASS++ )); else (( SUITE_FAIL++ )); fi
}

if [[ "$MODE" == "parallel" ]]; then
    pids=()
    for suite in "${SUITES[@]}"; do
        run_one_suite "$suite" &
        pids+=($!)
    done
    for pid in "${pids[@]}"; do wait "$pid" || true; done
else
    for suite in "${SUITES[@]}"; do run_one_suite "$suite"; done
fi

# ── Global summary ──
echo ""
echo "========================================"
echo " GLOBAL SUMMARY"
echo "========================================"
echo "Suites:   ${#SUITES[@]} (pass: $SUITE_PASS, fail: $SUITE_FAIL)"
echo "Asserts:  $(( _TAP_OK + _TAP_NOT_OK )) total"
echo "  Pass:   $_TAP_OK"
echo "  Fail:   $_TAP_NOT_OK"
echo "  Skip:   $_TAP_SKIP"
echo "========================================"
[[ "$SUITE_FAIL" -gt 0 ]] && exit 1
exit 0
```

### Runner flow:

```
run_tests.sh
  |
  +-- discover_suites() → finds tests/suites/test_*.sh matching FILTER
  |
  +-- For each suite:
  |     |
  |     +-- bash suite.sh --run
  |           |
  |           +-- run_suite()
  |                 |
  |                 +-- For each test_* function (sorted):
  |                       |
  |                       +-- ( subshell with trap cleanup )
  |                             |
  |                             +-- sandbox_new()
  |                             +-- sandbox_stage()  [copies + strips CRLF]
  |                             +-- run_script() / run_script_with_stdin()
  |                             +-- assert_*() calls → tap_ok/tap_not_ok → TAP output
  |                             +-- sandbox_cleanup()
  |
  +-- tap_summary()
  +-- Global summary block
  +-- exit 0 or 1
```


---

## 5. CRLF HANDLING STRATEGY

### The Problem

Every script in this repo has CRLF (`\r\n`) line endings. This breaks:

1. **Shebangs**: `#!/bin/bash\r` — kernel looks for interpreter `/bin/bash\r` which does not exist
2. **String comparisons**: `"hello\r"` != `"hello"`
3. **Alias definitions**: `alias ls="rm *"\r` creates alias with trailing `\r`
4. **Arithmetic**: `$(( 128 + $TRUEKNOWLEDGE\r ))` — syntax error

Confirmed via hex dump of `0-current_working_directory`:
```
00000000: 2321 2f62 696e 2f62 6173 680d 0a70 7764  #!/bin/bash..pwd
00000010: 0d0a                                     ..
```

### Three-Layer Defense

```
Layer 1: DETECTION (crlf_check)
  |
  |  Returns 0 if CRLF present, 1 if clean
  |  Used by: --crlf-check audit, conditional logic in runner
  |
Layer 2: PREPARATION (crlf_prepare / sandbox_stage)
  |
  |  When copying script to sandbox, strips \r and writes clean copy
  |  Original repo file is NEVER modified
  |  Sets CRLF_WAS_FIXED=1 for diagnostics
  |
Layer 3: EXECUTION (run_script)
  |
  |  Safety net: if staged file still has CRLF, strips before exec
  |  Creates temporary clean copy, executes that, removes after
  |  Sets RUN_CRLF_FIXED="true" for test assertions
```

### CRLF Fix Modes (config.sh)

| Mode | Behavior | When to use |
|------|----------|-------------|
| `"transparent"` | Strip silently and run | Default — tests should just work |
| `"warn"` | Strip, run, emit `# CRLF stripped from X` diagnostic | Development — see what was fixed |
| `"fail"` | Do not run, fail test with "CRLF detected" | Enforcement — require clean files |

### Why not fix the files permanently?

This is a student exercise repository. Students submit files and ALX auto-graders
check them. Our tests must work WITH the existing files, not modify them.
The CRLF stripping is purely at the test execution layer.

### Special case: `source` and `eval`

Scripts that set variables (`BETTY="Holberton"`) or aliases (`alias ls=...`)
must be `eval`-ed rather than run as subprocesses, because subprocess execution
loses variable/alias state. The `run_script_sourced` function strips CRLF
before eval-ing:

```bash
cleaned="$(crlf_strip "$script_path" | sed '1{/^#!/d}')"
eval "$cleaned"
```

The shebang line must be stripped because `eval "#!/bin/bash"` is a syntax error.


---

## 6. HANDLING STDIN-READING SCRIPTS

### Identification

Scripts that pipe from stdin (no file argument, will hang waiting for input):

| Script | Command | Test Input | Expected Output |
|--------|---------|------------|-----------------|
| `0x02/13-unique` | `sort \| uniq -u` | `hello\nworld\nhello\nfoo` | `foo\nworld` |
| `0x02/21-reverse` | `rev` | `hello world` | `dlrow olleh` |
| `0x02/102-acrostic` | `echo -en $(cut -c1 \| tr -d '\n')` | `Hello\nWorld` | `HW` |
| `0x02/103-the_biggest_fan` | `tail -n +2 \| cut -f1 \| sort \| uniq -c ...` | tabular data | formatted output |
| `0x03/100-rot13` | `tr 'A-Ma-mN-Zn-z' 'N-Zn-zA-Ma-m'` | `Hello` | `Uryyb` |
| `0x03/101-odd` | `paste - - \| cut -f1` | `a\nb\nc\nd` | `a\nc` |

### Strategy: `run_script_with_stdin`

```bash
run_script_with_stdin "13-unique" "hello\nworld\nhello\nfoo"
```

Implementation:
1. `printf '%b' "$stdin_data"` pipes data to the script (interprets `\n` as newlines)
2. `timeout ${STDIN_TIMEOUT_MS}s` kills the process if it hangs (default 2s)
3. If the script consumes all input and exits normally: `RUN_TIMED_OUT=false`
4. If the script waits for more input: `timeout` kills it, `RUN_TIMED_OUT=true`

### Scripts that read from hardcoded file paths

These scripts read from `/etc/passwd` or other system files:

| Script | File Read |
|--------|-----------|
| `0x02/22-users_and_homes` | `/etc/passwd` |
| `0x04/100-read_and_cut` | `/etc/passwd` |
| `0x04/101-tell_the_story_of_passwd` | `/etc/passwd` |
| `0x04/102-lets_parse_apache_logs` | `apache-access.log` (relative) |

**Strategy**: Run against real system files. These are read-only operations, safe to execute.
Assertions check output FORMAT (contains `root`, has correct delimiter pattern) rather than
exact content (which varies by system).

For `102-lets_parse_apache_logs` which reads a relative-path file, stage the apache log
into the sandbox via `precond_apache_log`.

---

## 7. HANDLING ENV-VAR-DEPENDENT SCRIPTS

### Requirements Map

| Script | Variables | Safe Values | Expected Output | Danger |
|--------|-----------|-------------|-----------------|--------|
| `8-true_knowledge` | `$TRUEKNOWLEDGE` | 64 | 192 | unset treated as 0 |
| `9-divide_and_rule` | `$POWER` `$DIVIDE` | 100, 5 | 20 | DIVIDE=0 crashes |
| `10-love_exponent_breath` | `$LOVE` `$BREATH` | 3, 2 | 8 | large values = memory |
| `11-binary_to_decimal` | `$BINARY` | 1010 | 10 | non-binary chars error |
| `13-print_float` | `$NUM` | 3.14159 | 3.14 | non-numeric error |
| `14-decimal_to_hexadecimal` | `$DECIMAL` | 255 | ff | negative numbers |
| `102-water_and_stir` | `$WATER` `$STIR` | water, stir | complex | empty strings |

### Strategy

1. **Inline env vars**: `POWER=100 DIVIDE=5 run_script "9-divide_and_rule"`
   Uses bash `VAR=val command` syntax — only affects that one subprocess invocation.
   No pollution of the test runner environment.

2. **Lookup table**: `SCRIPT_ENV_VARS` associative array in `env_utils.sh` maps
   script names to safe test values. Tests call `setup_script_env "script_name"`
   instead of hardcoding values.

3. **Known-bug documentation**: For `9-divide_and_rule`, explicitly test `DIVIDE=0`
   and EXPECT failure, documenting the missing input validation.

4. **Unset variable behavior**: Bash arithmetic `$(( 128 + $TRUEKNOWLEDGE ))` treats
   unset vars as 0 when `set -u` is NOT active in the target script. Tests document
   this: `TRUEKNOWLEDGE` unset gives output `128` (no error).

---

## 8. HANDLING DANGEROUS SCRIPTS

### Classification

**Category A — Destructive if sourced** (`0x03/0-alias`)
```bash
alias ls="rm *"
```
Strategy: NEVER source in our shell. Run in subprocess via `run_script`.
Verify alias definition by checking subprocess `alias ls` output.
Emit TAP diagnostic documenting the danger.

**Category B — Recursive system modification** (`0x01/14-change_owner_and_group`)
```bash
chown -R betty:holberton ./
```
Strategy: SKIP. Requires root for `chown` AND recursively modifies everything
in cwd. Even in sandbox, chown needs root. Document the `-R ./` anti-pattern.

**Category C — Wildcard permission pollution** (`0x01/11-directories_permissions`)
```bash
chmod a+X *
```
Strategy: Run in sandbox with controlled file set. The `*` glob only expands
to our staged test files. Document that in production this could affect
unintended files.

**Category D — Unbounded growth** (`0x05/manage_my_process`, `0x05/4-to_infinity_and_beyond`)
```bash
while (true); do echo "I am alive!" >> /tmp/my_process; sleep 2; done
```
Strategy: Use `timeout` (TEST_TIMEOUT_MS). Verify it DID time out
(`RUN_TIMED_OUT=true`), verify output contains expected text, kill background
processes via `pkill`.

**Category E — System service modification** (0x0B-web_server, 0x0F-load_balancer, 0x13-firewall, 0x14-mysql)
Strategy: SKIP entirely. Would require Docker containers or VMs for safe testing.
Document each skipped directory with reason in `skip_list.sh`.

**Category F — Network-dependent** (`0x01/100-Star_Wars`, 0x0A-ssh)
```bash
telnet towel.blinkenlights.nl
```
Strategy: SKIP. External network dependency makes tests non-reproducible.

### Skip list structure

`tests/skip_list.sh` declares an associative array:

```bash
declare -A SKIP_REASONS=(
    ["0x07"]="No executable scripts"
    ["0x09"]="Design/diagram exercises"
    ["0x0A"]="Requires SSH server + keys"
    ["0x0B"]="Requires nginx + root"
    ["0x0C"]="Requires running web stack"
    ["0x0E"]="Requires running web stack"
    ["0x0F"]="Requires HAProxy + servers"
    ["0x10"]="Requires SSL + nginx"
    ["0x12"]="Requires web stack + root"
    ["0x13"]="Requires UFW + root"
    ["0x14"]="Requires MySQL + root"
    ["0x15"]="Requires Flask server"
    ["0x16"]="Requires API + Redis"
    ["0x17"]="Requires running web stack"
    ["0x18"]="Requires monitoring setup"
    ["0x19"]="Written exercise"
    ["0x1A"]="Requires uWSGI + nginx"
    ["0x1B"]="Requires running web stack"
    ["command_line_for_the_win"]="Remote SSH exercise"
)
```


---

## 9. REPORTING FORMAT

### TAP v13 Compliance

The output follows Test Anything Protocol version 13. Example:

```
TAP version 13
# Running 8 suite(s) | timeout=5000ms | crlf=transparent

# --- test_0x00_shell_basics ---
1..32
ok 1 - 0-pwd: completes
ok 2 - 0-pwd: exit 0
ok 3 - 0-pwd: output is absolute path
ok 4 - 1-ls: completes
ok 5 - 1-ls: exit 0
not ok 6 - 6-mkdir: creates /tmp/holberton
  ---
  message: 'exit 1 (may already exist)'
  severity: fail
  ...
ok 7 - 6-mkdir: KNOWN BUG — fails on re-run
ok 8 - 13-ln: __ls__ -> /bin/ls
ok 9 - 13-ln: KNOWN BUG — fails on re-run
ok 10 - 17-mkdir_p: nested dirs
ok 11 - idempotent: 17-tree
...

# --- test_0x01_shell_permissions ---
1..25
ok 1 - 0-betty: requires betty user # SKIP needs root
ok 2 - 8-chmod007: exit 0
ok 3 - 8-chmod007: sets 007
...

========================================
 GLOBAL SUMMARY
========================================
Suites:   8 (pass: 7, fail: 1)
Asserts:  192 total
  Pass:   168
  Fail:   4
  Skip:   20
========================================
```

### TAP features used

| Feature | How we use it |
|---------|---------------|
| `1..N` plan | Each suite declares expected count via `tap_plan` |
| `ok N - desc` | Passed assertion |
| `not ok N - desc` | Failed assertion with YAML diagnostic block |
| `# SKIP reason` | Tests skipped due to missing deps or root requirement |
| `# TODO reason` | Tests for known bugs we expect to fail |
| `# comment` | Diagnostic output (suite headers, warnings) |
| `Bail out!` | Emergency stop if sandbox creation fails fatally |
| YAML block (`---` / `...`) | Structured failure info: message + severity |

### Exit codes

| Code | Meaning |
|------|---------|
| 0 | All suites passed (0 failures) |
| 1 | At least one suite had assertion failures |
| 2 | Suite crashed (unrecoverable error, e.g., sandbox creation failed) |

### TAP consumer compatibility

The output is parseable by:
- `prove` (Perl, ships with most Linux distros): `prove tests/run_tests.sh`
- `tap-viewer` or any TAP consumer
- CI systems with TAP plugins (Jenkins TAP plugin, GitHub Actions via tap-parser)
- Custom parsers: simple regex on `^ok` / `^not ok` lines


---

## 10. DOCUMENTATION STRUCTURE

### tests/docs/ARCHITECTURE.md

Covers:
- System overview: data flow from runner through suite to assertion to TAP output
- Why no bats/shunit2: zero-dependency requirement
- Why sandbox per test: isolation from side effects
- Why not fix CRLF permanently: exercise repo constraints
- How idempotency testing works: run twice, compare exit+stdout+filesystem
- File layout rationale

### tests/docs/WRITING_TESTS.md

Covers:
- Quick start: copy the bootstrap block, write test_ functions, count assertions for tap_plan
- Complete assertion reference table with signatures
- Pattern examples: pure output, stdin-reading, env-var, side-effect, skip
- How to count test points for tap_plan
- How to run a single suite: `bash tests/suites/test_0x00_shell_basics.sh --run`
- How to run all tests: `bash tests/run_tests.sh`
- Common pitfalls: forgetting sandbox_cleanup, mismatched tap_plan count

### tests/docs/KNOWN_ISSUES.md

Catalogs all bugs and anti-patterns found during test development:

**Non-idempotent scripts:**
- `0x00/6-firstdirectory`: `mkdir` without `-p`
- `0x00/7-movethatfile`: `mv` without existence check
- `0x00/13-symbolic_link`: `ln -s` without `-f`
- `0x02/9-duplicate_last_line`: appends on every run

**Dangerous patterns:**
- `0x03/0-alias`: `alias ls="rm *"` — destructive if sourced
- `0x01/14-change_owner_and_group`: `chown -R betty:holberton ./` — recursive from cwd
- `0x05/manage_my_process`: infinite append to `/tmp/my_process`

**Missing input validation:**
- `0x03/9-divide_and_rule`: no DIVIDE=0 check
- `0x03/10-love_exponent_breath`: no bounds on exponent

**CWD-dependent scripts** (list of all 8+ scripts)

**CRLF line endings** (all scripts affected, documented impact)

---

## APPENDIX A: COMPLETE TEST MATRIX

```
Topic                          Scripts  Testable  Skip  Est.Tests
0x00-shell_basics                 19       15       4      ~32
0x01-shell_permissions            22       10      12      ~25
0x02-shell_redirections           23       18       5      ~35
0x03-shell_variables              16       14       2      ~30
0x04-loops                        13       12       1      ~28
0x05-processes                    12        6       6      ~18
0x06-regex_ruby                    9        9       0      ~18
0x0D-puppet                        3        3*      0       ~6
                                 ---      ---     ---      ---
TOTAL                            117       87      30     ~192

* Puppet: syntax-only testing
```

## APPENDIX B: DEPENDENCY REQUIREMENTS

### Required (framework core)
- bash 4.0+ (associative arrays via `declare -A`)
- GNU coreutils: `mktemp`, `timeout`, `stat`, `tr`, `sort`, `uniq`, `find`, `wc`
- grep with `-P` (PCRE) for CRLF detection, OR fallback via `tr`-based method

### Optional (for specific suites)
- ruby — for `test_0x06_regex_ruby.sh` (suite auto-skips if missing)
- python3 — for any Python exercise scripts (none currently, but future-proofing)
- gcc — for `test_0x05_processes.sh` zombie.c compilation test
- puppet — for `test_0x0D_puppet.sh` syntax validation

### Not required (intentionally)
- bats, shunit2, or any external test framework
- Docker or containerization
- root/sudo access
- Network access
- CI/CD platform (works locally; CI integration is optional)

## APPENDIX C: IMPLEMENTATION ORDER

Recommended build sequence for someone implementing this design:

1. **Phase 1: Core library** (do first, test independently)
   - `config.sh` — trivial constants
   - `tap.sh` — write and test with manual `tap_ok`/`tap_not_ok` calls
   - `crlf.sh` — test against known-CRLF files in repo
   - `sandbox.sh` — test `sandbox_new`/`sandbox_cleanup` cycle
   - `assert.sh` — test each assertion function manually
   - `script_runner.sh` — test `run_script` on `0-current_working_directory`

2. **Phase 2: Simplest suite** (prove the framework works end-to-end)
   - `test_0x00_shell_basics.sh` — start with `0-pwd` (pure output),
     then add `17-tree` (idempotent), then harder ones

3. **Phase 3: Runner** (once one suite works)
   - `run_tests.sh` — discovery, execution, summary

4. **Phase 4: Remaining suites** (parallel effort possible)
   - `test_0x01` through `test_0x0D` — one at a time

5. **Phase 5: Documentation**
   - `ARCHITECTURE.md`, `WRITING_TESTS.md`, `KNOWN_ISSUES.md`
   - `skip_list.sh`

