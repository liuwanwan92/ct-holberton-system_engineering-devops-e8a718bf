#!/usr/bin/env bash
# tap.sh — TAP v13 协议输出
# 依赖: config.sh

# 开始 TAP 输出
tap_begin() {
    if [[ "$TAP_RAW" != "1" ]]; then
        echo ""
        echo -e "${C_BLUE}════════════════════════════════════════════════════════${C_RESET}"
        echo -e "${C_BLUE}  运维练习脚本自检框架${C_RESET}"
        echo -e "${C_BLUE}════════════════════════════════════════════════════════${C_RESET}"
        echo ""
    fi
    echo "TAP version 13"
}

# 声明测试总数
plan() {
    local n="$1"
    _TAP_PLANNED="$n"
    echo "1..$n"
}

# 内部：递增测试编号
_next_test() {
    _TAP_TEST_NUM=$(( _TAP_TEST_NUM + 1 ))
}

# 标记通过
ok() {
    local desc="$1"
    _next_test
    _TAP_PASS=$(( _TAP_PASS + 1 ))
    if [[ "$TAP_RAW" == "1" ]]; then
        echo "ok $_TAP_TEST_NUM - $desc"
    else
        echo -e "${C_GREEN}ok $_TAP_TEST_NUM${C_RESET} - $desc"
    fi
}

# 标记失败（附诊断信息）
not_ok() {
    local desc="$1"
    shift
    local diag="$*"
    _next_test
    _TAP_FAIL=$(( _TAP_FAIL + 1 ))
    if [[ "$TAP_RAW" == "1" ]]; then
        echo "not ok $_TAP_TEST_NUM - $desc"
    else
        echo -e "${C_RED}not ok $_TAP_TEST_NUM${C_RESET} - $desc"
    fi
    if [[ -n "$diag" ]]; then
        echo "  ---"
        # 将 diag 中的换行和键值对输出为 YAML 块
        while IFS= read -r line; do
            echo "  $line"
        done <<< "$diag"
        echo "  ..."
    fi
}

# 跳过测试
skip() {
    local desc="$1"
    local reason="$2"
    _next_test
    _TAP_SKIP=$(( _TAP_SKIP + 1 ))
    if [[ "$TAP_RAW" == "1" ]]; then
        echo "ok $_TAP_TEST_NUM - $desc # SKIP $reason"
    else
        echo -e "${C_YELLOW}ok $_TAP_TEST_NUM${C_RESET} - $desc ${C_YELLOW}# SKIP $reason${C_RESET}"
    fi
}

# 致命错误，中止
bail_out() {
    local reason="$1"
    echo "Bail out! $reason"
    exit 2
}

# 输出诊断注释行
diag() {
    local msg="$1"
    echo "# $msg"
}

# 设置当前 suite 标签
set_suite() {
    _CURRENT_SUITE="$1"
    diag ""
    diag "─── Suite: $1 ───"
}

# 汇总统计
tap_summary() {
    local total=$(( _TAP_PASS + _TAP_FAIL + _TAP_SKIP ))
    echo ""
    if [[ "$TAP_RAW" == "1" ]]; then
        echo "# pass $_TAP_PASS, fail $_TAP_FAIL, skip $_TAP_SKIP, total $total"
    else
        echo -e "${C_BLUE}──────────────────────────────────────────────────────${C_RESET}"
        if [[ "$_TAP_FAIL" -eq 0 ]]; then
            echo -e "  ${C_GREEN}✓ 通过: $_TAP_PASS${C_RESET}  ${C_YELLOW}⊘ 跳过: $_TAP_SKIP${C_RESET}  总计: $total"
        else
            echo -e "  ${C_GREEN}✓ 通过: $_TAP_PASS${C_RESET}  ${C_RED}✗ 失败: $_TAP_FAIL${C_RESET}  ${C_YELLOW}⊘ 跳过: $_TAP_SKIP${C_RESET}  总计: $total"
        fi
        if [[ "$_TAP_PLANNED" -gt 0 ]] && [[ "$total" -ne "$_TAP_PLANNED" ]]; then
            echo -e "  ${C_YELLOW}⚠ 计划 $_TAP_PLANNED 个测试，实际执行 $total 个${C_RESET}"
        fi
        echo -e "${C_BLUE}──────────────────────────────────────────────────────${C_RESET}"
        echo ""
    fi
}

# 返回退出码
tap_end() {
    tap_summary
    if [[ "$_TAP_FAIL" -gt 0 ]]; then
        return 1
    fi
    return 0
}
