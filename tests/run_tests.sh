#!/usr/bin/env bash
# run_tests.sh — 运维练习脚本自检框架 · 全局运行器
#
# 用法:
#   tests/run_tests.sh                  运行所有可测套件
#   tests/run_tests.sh 0x00 0x01       仅运行指定类别
#   tests/run_tests.sh --list           列出所有套件
#   tests/run_tests.sh --crlf-check     仅扫描 CRLF 问题
#   tests/run_tests.sh -v               详细输出
#   tests/run_tests.sh --tap            原始 TAP 输出（可接入 prove）
#
# 退出码:
#   0 = 全部通过
#   1 = 有失败
#   2 = 环境问题（缺工具等）

set -o pipefail

# ──────────────────────────────────────────────
# 定位自身
# ──────────────────────────────────────────────
_SELF_DIR="$(cd "$(dirname "$0")" && pwd)"

# ──────────────────────────────────────────────
# 加载核心库
# ──────────────────────────────────────────────
source "$_SELF_DIR/config.sh"
source "$_SELF_DIR/lib/tap.sh"
source "$_SELF_DIR/lib/crlf.sh"
source "$_SELF_DIR/lib/sandbox.sh"
source "$_SELF_DIR/lib/script_runner.sh"
source "$_SELF_DIR/lib/assert.sh"
source "$_SELF_DIR/lib/preconditions.sh"
source "$_SELF_DIR/lib/env_utils.sh"
source "$_SELF_DIR/skip_list.sh"

# ──────────────────────────────────────────────
# 退出时清理所有沙箱
# ──────────────────────────────────────────────
trap 'sandbox_cleanup_all' EXIT

# ──────────────────────────────────────────────
# 前置条件检查
# ──────────────────────────────────────────────
check_prerequisites() {
    local missing=()

    # bash >= 4.0（需要关联数组）
    if (( BASH_VERSINFO[0] < 4 )); then
        missing+=("bash >= 4.0 (current: $BASH_VERSION)")
    fi

    # 必要工具
    for cmd in timeout stat find tr mktemp; do
        if ! command -v "$cmd" &>/dev/null; then
            missing+=("$cmd")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "缺少前置条件:" >&2
        for m in "${missing[@]}"; do
            echo "  - $m" >&2
        done
        exit 2
    fi
}

# ──────────────────────────────────────────────
# 发现可用测试套件
# ──────────────────────────────────────────────
discover_suites() {
    local suites=()
    for f in "$_SELF_DIR/suites"/test_*.sh; do
        [[ -f "$f" ]] && suites+=("$f")
    done
    echo "${suites[@]}"
}

# 从套件文件名提取标签（如 test_0x00_shell_basics.sh → 0x00）
suite_label_from_file() {
    local f="$1"
    basename "$f" | sed 's/^test_//; s/_.*$//'
}

# ──────────────────────────────────────────────
# 列出所有套件
# ──────────────────────────────────────────────
list_suites() {
    echo "可用测试套件:"
    echo ""
    for f in $(discover_suites); do
        local label
        label="$(suite_label_from_file "$f")"
        local name
        name="$(basename "$f" .sh | sed 's/^test_//')"
        echo "  $label  $name"
    done
    echo ""
    echo "SKIP 的目录 (需要 root/网络/服务):"
    for dir in "${!SKIP_REASONS[@]}"; do
        echo "  $dir: ${SKIP_REASONS[$dir]}"
    done
}

# ──────────────────────────────────────────────
# 解析命令行参数
# ──────────────────────────────────────────────
FILTER_SUITES=()
ACTION="run"

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --list|-l)
                ACTION="list"
                shift
                ;;
            --crlf-check)
                ACTION="crlf"
                shift
                ;;
            --tap)
                TAP_RAW=1
                shift
                ;;
            -v|--verbose)
                VERBOSE=1
                shift
                ;;
            -h|--help)
                ACTION="help"
                shift
                ;;
            -*)
                echo "未知选项: $1" >&2
                echo "用法: $0 [0xNN ...] [--list] [--crlf-check] [-v] [--tap]" >&2
                exit 2
                ;;
            *)
                FILTER_SUITES+=("$1")
                shift
                ;;
        esac
    done
}

show_help() {
    cat << 'EOF'
运维练习脚本自检框架

用法:
  tests/run_tests.sh [选项] [类别...]

选项:
  -h, --help          显示帮助
  -l, --list          列出所有可用套件
  --crlf-check        仅扫描 CRLF 行尾问题
  -v, --verbose       详细输出
  --tap               原始 TAP v13 输出（可接入 prove 等工具）

类别:
  指定要运行的类别编号（如 0x00, 0x01）。
  不指定则运行所有可测套件。

示例:
  tests/run_tests.sh                    运行所有套件
  tests/run_tests.sh 0x00 0x02         仅运行 0x00 和 0x02
  tests/run_tests.sh -v                详细模式
  tests/run_tests.sh --crlf-check      扫描 CRLF 问题

退出码:
  0 = 全部通过
  1 = 有测试失败
  2 = 环境问题

EOF
}

# ──────────────────────────────────────────────
# 主流程
# ──────────────────────────────────────────────
main() {
    parse_args "$@"

    case "$ACTION" in
        help)
            show_help
            exit 0
            ;;
        list)
            list_suites
            exit 0
            ;;
        crlf)
            tap_begin
            crlf_audit
            exit $?
            ;;
    esac

    # 前置条件检查
    check_prerequisites

    # 发现套件
    local all_suites
    read -ra all_suites <<< "$(discover_suites)"

    if [[ ${#all_suites[@]} -eq 0 ]]; then
        echo "未发现测试套件 (tests/suites/ 为空)" >&2
        exit 2
    fi

    # 过滤（如果指定了类别）
    local run_suites=()
    if [[ ${#FILTER_SUITES[@]} -gt 0 ]]; then
        for suite_file in "${all_suites[@]}"; do
            local label
            label="$(suite_label_from_file "$suite_file")"
            for filter in "${FILTER_SUITES[@]}"; do
                if [[ "$label" == "$filter" ]]; then
                    run_suites+=("$suite_file")
                    break
                fi
            done
        done
        if [[ ${#run_suites[@]} -eq 0 ]]; then
            echo "未找到匹配的套件: ${FILTER_SUITES[*]}" >&2
            echo "可用套件: $(list_suites)" >&2
            exit 2
        fi
    else
        run_suites=("${all_suites[@]}")
    fi

    # 开始测试
    tap_begin

    diag "仓库: $REPO_ROOT"
    diag "超时: ${TEST_TIMEOUT}s"
    diag "CRLF: $CRLF_MODE"
    diag ""

    # 加载并运行每个套件
    for suite_file in "${run_suites[@]}"; do
        source "$suite_file"

        # 从文件名推导 run_suite_XXXX 函数名
        local label
        label="$(suite_label_from_file "$suite_file")"
        # 将 0x00 转为 run_suite_0x00
        local func_name="run_suite_${label}"

        if declare -F "$func_name" &>/dev/null; then
            "$func_name"
        else
            diag "警告: $suite_file 未定义 $func_name 函数，跳过"
        fi
    done

    # 汇总
    tap_end
    return $?
}

main "$@"
