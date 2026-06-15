#!/usr/bin/env bash
# ============================================================================
# tests/lib.sh — Shell exercise acceptance-test framework
# ============================================================================
#
# 用法（在 check.sh 或单个测试模块里 source 本文件）:
#
#   source tests/lib.sh
#
# 每个测试用例的标准流程:
#
#   start_case "描述" "dir/script"          # 创建隔离沙箱 + 复制 fixture
#   set_stdin "输入数据"                     # (可选) 为脚本提供 stdin
#   run_script                               # 执行脚本, 捕获 stdout/stderr/rc
#   assert_output_equals "期望输出"          # 对比输出 (也可用其他断言)
#   end_case                                 # 清理沙箱, 记录结果
#
# 失败时框架自动输出:
#   - 脚本路径与实际退出码
#   - stdout / stderr 全文
#   - 沙箱目录快照 (ls -la)
#   - 与期望输出的 diff
#   → 据此可区分: 脚本逻辑错误 / fixture 缺失 / 上一个用例污染了环境
#
# 所有以 _check_ 或 _ 开头的函数为内部使用; 测试编写者只需调用公开 API。
# ============================================================================

set -u  # 未定义变量立即报错; 不用 -e 以免干扰测试流程

# ── 路径 ─────────────────────────────────────────────────────────────────────
# CHECK_ROOT: 仓库根目录, 由 check.sh 在 source 前设好;
#             若未设, 则根据 lib.sh 自身位置推导.
if [[ -z "${CHECK_ROOT:-}" ]]; then
    CHECK_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi
_TEST_LIB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── 日志目录 ──────────────────────────────────────────────────────────────────
: "${CHECK_LOG_DIR:=${_TEST_LIB}/log}"
mkdir -p "$CHECK_LOG_DIR" 2>/dev/null || true
_LOG_FILE="${CHECK_LOG_DIR}/check_$(date +%Y%m%d_%H%M%S).log"

# ── 计数器 ────────────────────────────────────────────────────────────────────
CASES=0
PASSED=0
FAILED=0
SKIPPED=0
_CURRENT_SANDBOX=""
_CURRENT_SCRIPT=""
_CURRENT_STDOUT=""
_CURRENT_STDERR=""
_CURRENT_RC=""
_ASSERT_FAILED=0
_STDIN_FILE=""

# ── 颜色 ──────────────────────────────────────────────────────────────────────
if [[ -t 2 ]]; then
    _C_RED=$'\033[1;31m';  _C_GREEN=$'\033[1;32m';  _C_YELLOW=$'\033[1;33m'
    _C_CYAN=$'\033[1;36m'; _C_DIM=$'\033[2m';       _C_BOLD=$'\033[1m'
    _C_RESET=$'\033[0m'
else
    _C_RED='' _C_GREEN='' _C_YELLOW='' _C_CYAN='' _C_DIM='' _C_BOLD='' _C_RESET=''
fi

# ============================================================================
# 内部工具
# ============================================================================

_log() {
    local ts
    ts=$(date '+%H:%M:%S')
    printf '%s[%s]%s %s\n' "$_C_DIM" "$ts" "$_C_RESET" "$*" >&2
    printf '[%s] %s\n' "$ts" "$*" >> "$_LOG_FILE" 2>/dev/null || true
}

# ============================================================================
# 公开 API — 沙箱生命周期
# ============================================================================

# prepare_fixture "dir" "file1" "file2" ...
#   把指定文件从仓库 dir/ 复制到 _fixtures/ 暂存区, 供 start_case 使用.
prepare_fixture() {
    local src_dir="$1"; shift
    local dest="${_TEST_LIB}/_fixtures/${src_dir}"
    mkdir -p "$dest"
    for f in "$@"; do
        cp "${CHECK_ROOT}/${src_dir}/${f}" "$dest/" 2>/dev/null || {
            _log "${_C_YELLOW}WARN${_C_RESET}: fixture ${src_dir}/${f} 不存在"
        }
    done
}

# start_case "描述" "dir/script"
start_case() {
    local desc="${1:-unnamed}"
    local script_path="${2:-}"

    # 如果上一个 case 没 end, 先补上
    if [[ -n "$_CURRENT_SANDBOX" ]]; then
        _check_end_silent
    fi

    CASES=$((CASES + 1))
    _ASSERT_FAILED=0
    _STDIN_FILE=""

    printf '\n%s─── case %d: %s ───%s\n' "$_C_CYAN" "$CASES" "$desc" "$_C_RESET" >&2
    _log "case ${CASES}: ${desc} [script: ${script_path}]"

    # 创建沙箱
    _CURRENT_SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/check.XXXXXX")"
    mkdir -p "${_CURRENT_SANDBOX}/sandbox"

    _CURRENT_SCRIPT="${CHECK_ROOT}/${script_path}"

    # 复制 fixture
    local fix_key
    fix_key="$(dirname "$script_path")"
    if [[ -d "${_TEST_LIB}/_fixtures/${fix_key}" ]]; then
        cp -a "${_TEST_LIB}/_fixtures/${fix_key}/." "${_CURRENT_SANDBOX}/sandbox/" 2>/dev/null || true
    fi

    # 符号链接脚本
    if [[ -f "$_CURRENT_SCRIPT" ]]; then
        ln -sf "$_CURRENT_SCRIPT" "${_CURRENT_SANDBOX}/sandbox/__script__"
    fi

    # 进入沙箱
    _CURRENT_SANDBOX_PREV_DIR="$(pwd)"
    cd "${_CURRENT_SANDBOX}/sandbox"
    _log "  sandbox: ${_CURRENT_SANDBOX}/sandbox"
    _log "  sandbox ls: $(ls -A 2>/dev/null || echo '(empty)')"
}

# set_stdin "data"
#   为下一次 run_script 提供标准输入. 在 run_script 之前调用.
set_stdin() {
    if [[ -z "$_CURRENT_SANDBOX" ]]; then
        _log "set_stdin: 无活跃 case"; return 1
    fi
    _STDIN_FILE="${_CURRENT_SANDBOX}/stdin_input"
    printf '%s' "$1" > "$_STDIN_FILE"
}

# run_script [args...]
run_script() {
    if [[ ! -f "${_CURRENT_SANDBOX}/sandbox/__script__" ]]; then
        _CURRENT_RC=127; _CURRENT_STDOUT=""; _CURRENT_STDERR="脚本文件缺失: ${_CURRENT_SCRIPT}"
        _log "  ${_C_RED}脚本文件缺失${_C_RESET}: ${_CURRENT_SCRIPT}"
        return 1
    fi
    if [[ ! -x "$_CURRENT_SCRIPT" ]]; then
        _CURRENT_RC=126; _CURRENT_STDOUT=""; _CURRENT_STDERR="无执行权限: ${_CURRENT_SCRIPT}"
        _log "  ${_C_RED}无执行权限${_C_RESET}: ${_CURRENT_SCRIPT}"
        return 1
    fi

    local stdout_f="${_CURRENT_SANDBOX}/stdout"
    local stderr_f="${_CURRENT_SANDBOX}/stderr"

    # 用子 shell 执行, $? 正确反映脚本退出码
    if [[ -n "$_STDIN_FILE" ]]; then
        (bash "$_CURRENT_SCRIPT" "$@" < "$_STDIN_FILE" >"$stdout_f" 2>"$stderr_f")
    else
        (bash "$_CURRENT_SCRIPT" "$@" >"$stdout_f" 2>"$stderr_f")
    fi
    _CURRENT_RC=$?
    _CURRENT_STDOUT="$(cat "$stdout_f")"
    _CURRENT_STDERR="$(cat "$stderr_f")"
    _STDIN_FILE=""

    _log "  exit_code=${_CURRENT_RC}"
    if [[ -n "$_CURRENT_STDOUT" ]]; then
        _log "  stdout: $(printf '%s' "$_CURRENT_STDOUT" | head -c 200)"
    fi
    if [[ -n "$_CURRENT_STDERR" ]]; then
        _log "  stderr: $(printf '%s' "$_CURRENT_STDERR" | head -c 200)"
    fi
    return 0
}

# end_case
end_case() {
    if [[ -z "$_CURRENT_SANDBOX" ]]; then
        _log "end_case: 无活跃 case"; return 0
    fi

    if [[ $_ASSERT_FAILED -gt 0 ]]; then
        FAILED=$((FAILED + 1))
        _check_dump_diagnostics
        if [[ "${CHECK_KEEP_SANDBOX:-0}" == "1" ]]; then
            _log "  ${_C_YELLOW}保留沙箱${_C_RESET}: ${_CURRENT_SANDBOX}/sandbox"
        else
            rm -rf "$_CURRENT_SANDBOX"
        fi
    else
        PASSED=$((PASSED + 1))
        printf '  %s✓ PASS%s\n' "$_C_GREEN" "$_C_RESET" >&2
        rm -rf "$_CURRENT_SANDBOX"
    fi

    cd "$_CURRENT_SANDBOX_PREV_DIR" 2>/dev/null || true
    _CURRENT_SANDBOX=""
    _CURRENT_SCRIPT=""; _CURRENT_STDOUT=""; _CURRENT_STDERR=""; _CURRENT_RC=""
}

# skip_case "原因"
skip_case() {
    local reason="${1:-无}"
    if [[ -n "$_CURRENT_SANDBOX" ]]; then
        cd "$_CURRENT_SANDBOX_PREV_DIR" 2>/dev/null || true
        rm -rf "$_CURRENT_SANDBOX"
        _CURRENT_SANDBOX=""
    fi
    SKIPPED=$((SKIPPED + 1))
    printf '  %s⊘ SKIP%s: %s\n' "$_C_YELLOW" "$_C_RESET" "$reason" >&2
    _log "  SKIP: ${reason}"
}

# ============================================================================
# 公开 API — 断言
# ============================================================================

assert_exit_code() {
    local expected="$1"
    if [[ "$_CURRENT_RC" == "$expected" ]]; then
        _log "  ✓ exit_code == ${expected}"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ exit_code: expected ${expected}, got ${_CURRENT_RC}${_C_RESET}"
    return 1
}

# assert_output_equals "expected" — 逐字节比较 stdout.
assert_output_equals() {
    local expected="$1"
    if [[ "$_CURRENT_STDOUT" == "$expected" ]]; then
        _log "  ✓ output matches"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ output mismatch${_C_RESET}"
    if [[ -n "$_CURRENT_SANDBOX" ]]; then
        printf '%s' "$expected" > "${_CURRENT_SANDBOX}/expected"
        printf '%s' "$_CURRENT_STDOUT"  > "${_CURRENT_SANDBOX}/actual"
    fi
    return 1
}

assert_output_contains() {
    local needle="$1"
    if printf '%s' "$_CURRENT_STDOUT" | grep -qF -- "$needle"; then
        _log "  ✓ output contains '${needle}'"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ output missing '${needle}'${_C_RESET}"; return 1
}

assert_output_matches() {
    local pattern="$1"
    if printf '%s' "$_CURRENT_STDOUT" | grep -qE -- "$pattern"; then
        _log "  ✓ output matches /${pattern}/"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ output doesn't match /${pattern}/${_C_RESET}"; return 1
}

assert_output_empty() {
    if [[ -z "$_CURRENT_STDOUT" ]]; then
        _log "  ✓ output is empty"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ expected empty output, got: $(printf '%s' "$_CURRENT_STDOUT" | head -c 200)${_C_RESET}"
    return 1
}

assert_file_exists() {
    local f="${1:-}"; local target="${_CURRENT_SANDBOX}/sandbox/${f}"
    if [[ -e "$target" || -L "$target" ]]; then
        _log "  ✓ exists: ${f}"; return 0
    fi
    _ASSERT_FAILED=1; _log "  ${_C_RED}✗ missing: ${f}${_C_RESET}"; return 1
}

assert_file_not_exists() {
    local f="${1:-}"; local target="${_CURRENT_SANDBOX}/sandbox/${f}"
    if [[ ! -e "$target" && ! -L "$target" ]]; then
        _log "  ✓ not exists: ${f}"; return 0
    fi
    _ASSERT_FAILED=1; _log "  ${_C_RED}✗ should not exist: ${f}${_C_RESET}"; return 1
}

assert_dir_exists() {
    local d="${1:-}"; local target="${_CURRENT_SANDBOX}/sandbox/${d}"
    if [[ -d "$target" ]]; then
        _log "  ✓ dir exists: ${d}"; return 0
    fi
    _ASSERT_FAILED=1; _log "  ${_C_RED}✗ dir missing: ${d}${_C_RESET}"; return 1
}

# assert_file_perm "mode" "path"  — mode 为八进制数字 (如 755, 007)
assert_file_perm() {
    local expected="$1"; local f="${2:-}"
    local target="${_CURRENT_SANDBOX}/sandbox/${f}"
    if [[ ! -e "$target" ]]; then
        _ASSERT_FAILED=1
        _log "  ${_C_RED}✗ perm check: ${f} 不存在${_C_RESET}"; return 1
    fi
    local actual
    actual="$(stat -c '%a' "$target" 2>/dev/null)" || \
    actual="$(stat -f '%Lp' "$target" 2>/dev/null)" || actual="??"
    if [[ "$actual" == "$expected" ]]; then
        _log "  ✓ perm ${f} == ${expected}"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ perm ${f}: expected ${expected}, got ${actual}${_C_RESET}"
    return 1
}

assert_is_symlink() {
    local f="${1:-}"; local target="${_CURRENT_SANDBOX}/sandbox/${f}"
    if [[ -L "$target" ]]; then
        _log "  ✓ symlink: ${f}"; return 0
    fi
    _ASSERT_FAILED=1; _log "  ${_C_RED}✗ not a symlink: ${f}${_C_RESET}"; return 1
}

assert_stderr_contains() {
    local needle="$1"
    if printf '%s' "$_CURRENT_STDERR" | grep -qF -- "$needle"; then
        _log "  ✓ stderr contains '${needle}'"; return 0
    fi
    _ASSERT_FAILED=1
    _log "  ${_C_RED}✗ stderr missing '${needle}'${_C_RESET}"; return 1
}

# sandbox_path [relpath] — 打印沙箱绝对路径 (便于测试函数自行读取沙箱文件)
sandbox_path() {
    printf '%s/sandbox/%s' "$_CURRENT_SANDBOX" "${1:-}"
}

# ============================================================================
# 公开 API — 汇总
# ============================================================================

pass_rate() {
    local total=$((PASSED + FAILED))
    printf '\n%s═══════════════════════════════════════%s\n' "$_C_BOLD" "$_C_RESET" >&2
    printf '%s  结果  %s\n' "$_C_BOLD" "$_C_RESET" >&2
    printf '  通过: %s%d%s\n' "$_C_GREEN" "$PASSED" "$_C_RESET" >&2
    printf '  失败: %s%d%s\n' "$_C_RED"   "$FAILED" "$_C_RESET" >&2
    printf '  跳过: %s%d%s\n' "$_C_YELLOW" "$SKIPPED" "$_C_RESET" >&2
    printf '  总计: %d (含跳过 %d)\n' "$total" "$SKIPPED" >&2
    printf '%s═══════════════════════════════════════%s\n' "$_C_BOLD" "$_C_RESET" >&2
    _log "LOG: ${_LOG_FILE}"

    if [[ "$FAILED" -gt 0 ]]; then
        printf '\n%s  ✗ 有 %d 个用例失败%s\n' "$_C_RED" "$FAILED" "$_C_RESET" >&2
        printf '  提示: CHECK_KEEP_SANDBOX=1 保留失败沙箱; -v 详细模式\n' >&2
        printf '  日志: %s\n' "$_LOG_FILE" >&2
        return 1
    else
        printf '\n%s  ✓ 全部通过%s\n' "$_C_GREEN" "$_C_RESET" >&2
        return 0
    fi
}

reset_counters() {
    CASES=0; PASSED=0; FAILED=0; SKIPPED=0; _ASSERT_FAILED=0
}

# ============================================================================
# 内部 — 诊断
# ============================================================================

_check_dump_diagnostics() {
    printf '  %s── 诊断上下文 ──%s\n' "$_C_RED" "$_C_RESET" >&2
    printf '  脚本: %s\n'  "${_CURRENT_SCRIPT:-?}" >&2
    printf '  退出码: %s\n' "${_CURRENT_RC:-?}" >&2

    if [[ -n "$_CURRENT_STDOUT" ]]; then
        printf '  stdout:\n' >&2
        printf '%s\n' "$_CURRENT_STDOUT" | sed 's/^/    | /' >&2
    else
        printf '  stdout: (空)\n' >&2
    fi

    if [[ -n "$_CURRENT_STDERR" ]]; then
        printf '  stderr:\n' >&2
        printf '%s\n' "$_CURRENT_STDERR" | sed 's/^/    | /' >&2
    fi

    # 沙箱快照
    if [[ -n "$_CURRENT_SANDBOX" && -d "${_CURRENT_SANDBOX}/sandbox" ]]; then
        printf '  sandbox ls -la:\n' >&2
        ls -la "${_CURRENT_SANDBOX}/sandbox" 2>/dev/null | sed 's/^/    | /' >&2
    fi

    # diff
    if [[ -n "$_CURRENT_SANDBOX" && -f "${_CURRENT_SANDBOX}/expected" ]]; then
        printf '  diff (期望 vs 实际):\n' >&2
        diff --unified=3 "${_CURRENT_SANDBOX}/expected" "${_CURRENT_SANDBOX}/actual" 2>/dev/null \
            | sed 's/^/    | /' >&2
        printf '  ── 排查思路 ──\n' >&2
        printf '    脚本写错   → 检查 diff 中 ± 行, 对照脚本源码\n' >&2
        printf '    环境没准备好 → 检查 sandbox ls 里 fixture 是否齐全\n' >&2
        printf '    环境被污染   → 对比单独跑 vs 批量跑时的 sandbox ls 差异\n' >&2
    fi
}

_check_end_silent() {
    if [[ -z "$_CURRENT_SANDBOX" ]]; then return; fi
    FAILED=$((FAILED + 1))
    _log "  ${_C_RED}✗ 上一个 case 未调用 end_case${_C_RESET}"
    cd "$_CURRENT_SANDBOX_PREV_DIR" 2>/dev/null || true
    rm -rf "$_CURRENT_SANDBOX"
    _CURRENT_SANDBOX=""
}

# ============================================================================
# Fixture 清理 (进程退出时自动调用)
# ============================================================================
_check_cleanup() {
    rm -rf "${_TEST_LIB}/_fixtures" 2>/dev/null || true
    if [[ -n "$_CURRENT_SANDBOX" ]]; then
        rm -rf "$_CURRENT_SANDBOX" 2>/dev/null || true
    fi
}
trap _check_cleanup EXIT
