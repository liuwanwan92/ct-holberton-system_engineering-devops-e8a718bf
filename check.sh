#!/usr/bin/env bash
# ============================================================================
# check.sh — Shell 练习脚本验收入口
# ============================================================================
#
# 用法:
#   bash check.sh                 # 运行全部模块
#   bash check.sh basics          # 只跑 0x00-shell_basics
#   bash check.sh permissions     # 只跑 0x01-shell_permissions
#   bash check.sh redirections    # 只跑 0x02-shell_redirections
#   bash check.sh variables       # 只跑 0x03-shell_variables_expansions
#   bash check.sh regression      # 只跑回归用例
#   bash check.sh -v              # 详细模式 (保留失败沙箱)
#   bash check.sh -h              # 帮助
#
# 环境变量:
#   CHECK_KEEP_SANDBOX=1          # 保留失败用例的沙箱目录供排查
#   CHECK_LOG_DIR=path            # 自定义日志输出目录 (默认 tests/log)
#
# 退出码:
#   0  全部通过
#   1  有用例失败
# ============================================================================

set -uo pipefail
# 注意: 不用 set -e, 因为断言函数会返回非零值来表示测试失败,
# 这是正常流程, 不应终止整个脚本.

# ── 定位仓库根目录 ────────────────────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export CHECK_ROOT="$SCRIPT_DIR"

# ── 加载测试框架 ──────────────────────────────────────────────────────────────
source "${CHECK_ROOT}/tests/lib.sh"

# ── 帮助 ──────────────────────────────────────────────────────────────────────
usage() {
    sed -n '3,/^# ====/{ /^# ====/d; s/^# \?//p }' "$0"
    exit 0
}

# ── 参数解析 ──────────────────────────────────────────────────────────────────
RUN_REGRESSION=false
MODULES=()

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)     usage ;;
        -v|--verbose)  export CHECK_KEEP_SANDBOX=1; shift ;;
        basics)        MODULES+=("test_shell_basics");       shift ;;
        permissions)   MODULES+=("test_shell_permissions");  shift ;;
        redirections)  MODULES+=("test_shell_redirections"); shift ;;
        variables)     MODULES+=("test_shell_variables");    shift ;;
        regression)    RUN_REGRESSION=true; shift ;;
        *)
            echo "未知参数: $1" >&2
            echo "运行 bash check.sh -h 查看帮助" >&2
            exit 1
            ;;
    esac
done

# 默认: 全部模块
if [[ ${#MODULES[@]} -eq 0 && "$RUN_REGRESSION" == false ]]; then
    MODULES=(
        test_shell_basics
        test_shell_permissions
        test_shell_redirections
        test_shell_variables
    )
    RUN_REGRESSION=true
fi

# ── 回归测试 (先于模块运行, 计数器隔离) ──
if [[ "$RUN_REGRESSION" == true ]]; then
    source "${CHECK_ROOT}/tests/test_regression.sh"
    regtest_run
fi

# ── 模块测试 ──
for mod in "${MODULES[@]}"; do
    # 将模块名映射到文件名
    case "$mod" in
        test_shell_basics)       _file="test_shell_basics.sh" ;;
        test_shell_permissions)  _file="test_shell_permissions.sh" ;;
        test_shell_redirections) _file="test_shell_redirections.sh" ;;
        test_shell_variables)    _file="test_shell_variables.sh" ;;
        *)                       _file="${mod}.sh" ;;
    esac

    if [[ -f "${CHECK_ROOT}/tests/${_file}" ]]; then
        printf '\n%s▶ 加载模块: %s%s\n' "$_C_BOLD" "$_file" "$_C_RESET" >&2
        source "${CHECK_ROOT}/tests/${_file}"
        if declare -F "$mod" >/dev/null 2>&1; then
            "$mod"
        else
            _log "${_C_YELLOW}模块 ${_file} 未定义 ${mod}()${_C_RESET}"
        fi
    else
        _log "${_C_RED}模块文件不存在: tests/${_file}${_C_RESET}"
    fi
done

# ── 汇总 ──
pass_rate
