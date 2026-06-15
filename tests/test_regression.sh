#!/usr/bin/env bash
# tests/test_regression.sh — 回归用例: 复现"批量跑才误判"
#
# 背景:  在干净 Ubuntu 容器里批量验收时, 目录切换 / 列表 / 权限相关脚本
#        偶尔 "失败", 但单独跑又全对.  根因是相邻用例共享 CWD,
#        上一个用例留下的文件污染了下一个用例的 ls / find / stat 输出.
#
# 演示 A: 无隔离批量 — 在同一个目录里依次跑, 残留文件导致假失败
# 演示 B: 沙箱隔离   — 用 lib.sh start_case 给每个用例独立目录, 全部通过

# ============================================================================
# 演示 A: 无隔离 — 在共享目录里直接跑脚本
# ============================================================================

_regtest_polluted() {
    local D_BASICS="0x00-shell_basics"
    local D_REDIR="0x02-shell_redirections"
    local shared_dir fail=0 pass=0

    shared_dir="$(mktemp -d "${TMPDIR:-/tmp}/polluted.XXXXXX")"
    cd "$shared_dir"
    _log "  [polluted] 共享目录: ${shared_dir}"

    # --- A1: pwd ---
    local out_a1
    out_a1="$(bash "${CHECK_ROOT}/${D_BASICS}/0-current_working_directory" 2>/dev/null)"
    if [[ "$out_a1" == "$shared_dir" ]]; then
        pass=$((pass + 1))
        _log "  [polluted] A1 pwd  ✓"
    else
        fail=$((fail + 1))
        _log "  [polluted] A1 pwd  ✗ (got: ${out_a1})"
    fi

    # --- A2: 模拟前一个用例留下的副作用 ---
    touch "leftover_from_previous_test"
    mkdir -p "stale_dir"
    _log "  [polluted] A2 创建残留: leftover_from_previous_test, stale_dir/"

    # --- A3: ls — 期望只看到脚本自身产物, 但残留文件让输出多了条目 ---
    local out_a3
    out_a3="$(bash "${CHECK_ROOT}/${D_BASICS}/1-listit" 2>/dev/null)"
    if printf '%s' "$out_a3" | grep -q "leftover_from_previous_test"; then
        fail=$((fail + 1))
        _log "  [polluted] A3 ls   ✗ (输出被残留文件污染)"
    else
        pass=$((pass + 1))
        _log "  [polluted] A3 ls   ✓"
    fi

    # --- A4: find . -mindepth 1 -type d | wc -l ---
    #     期望空目录输出 0, 但 stale_dir 让输出变成 1
    local out_a4
    out_a4="$(bash "${CHECK_ROOT}/${D_REDIR}/11-directories" 2>/dev/null)"
    out_a4="$(printf '%s' "$out_a4" | tr -d '[:space:]')"
    if [[ "$out_a4" == "0" ]]; then
        pass=$((pass + 1))
        _log "  [polluted] A4 find ✓"
    else
        fail=$((fail + 1))
        _log "  [polluted] A4 find ✗ (期望 0, 得到 ${out_a4} — stale_dir 污染)"
    fi

    # 清理
    cd "${_regtest_home:-/tmp}" 2>/dev/null || true
    rm -rf "$shared_dir"

    _log "  [polluted] 小结: ${pass} 通过, ${fail} 失败"
    [[ $fail -gt 0 ]]   # 返回: 有假失败 → 0 (符合预期)
}

# ============================================================================
# 演示 B: 有隔离 — 用 lib.sh 沙箱
# ============================================================================

_regtest_isolated() {
    local D_BASICS="0x00-shell_basics"
    local D_REDIR="0x02-shell_redirections"

    # B1: pwd
    start_case "[isolated] B1: pwd" "${D_BASICS}/0-current_working_directory"
    run_script
    assert_output_equals "$(pwd)"
    end_case

    # 模拟 "上一个用例" 在当前 shell 留下的污染
    # (start_case 会给下一个用例创建全新沙箱, 所以这些残留不会影响 B3)
    touch "leftover_from_previous_test" 2>/dev/null || true
    mkdir -p "stale_dir" 2>/dev/null || true

    # B2: ls — 沙箱应干净
    start_case "[isolated] B2: ls (无残留)" "${D_BASICS}/1-listit"
    run_script
    assert_exit_code 0
    if printf '%s' "$_CURRENT_STDOUT" | grep -q "leftover_from_previous_test"; then
        _ASSERT_FAILED=1
        _log "  ✗ 沙箱被污染! (不应发生)"
    else
        _log "  ✓ 沙箱干净: 无残留文件"
    fi
    end_case

    # B3: find dirs — 沙箱应无 stale_dir
    start_case "[isolated] B3: find dirs (无残留)" "${D_REDIR}/11-directories"
    run_script
    assert_exit_code 0
    assert_output_equals "0"
    end_case

    # 清理当前 shell 残留
    rm -f "leftover_from_previous_test" 2>/dev/null || true
    rm -rf "stale_dir" 2>/dev/null || true
}

# ============================================================================
# 主入口
# ============================================================================

regtest_run() {
    _log "╔═══════════════════════════════════════╗"
    _log "║  回归测试: 批量运行误判复现           ║"
    _log "╚═══════════════════════════════════════╝"

    # 保存外层计数器
    local s_CASES=$CASES s_PASSED=$PASSED s_FAILED=$FAILED s_SKIPPED=$SKIPPED
    local s_ASSERT=$_ASSERT_FAILED
    _regtest_home="$(pwd)"

    # ── 演示 A: 无隔离 → 应有假失败 ──
    reset_counters
    _log "─── 演示 A: 无隔离批量运行 ───"
    local polluted_ok=false
    if _regtest_polluted; then
        polluted_ok=true
        _log "  → A: 检测到假失败 (符合预期)"
    else
        _log "  ${_C_RED}→ A: 未检测到假失败 — 回归前提不成立${_C_RESET}"
    fi

    # ── 演示 B: 沙箱隔离 → 应全通过 ──
    reset_counters
    _log "─── 演示 B: 沙箱隔离批量运行 ───"
    _regtest_isolated
    local isolated_fail=$FAILED

    if [[ $isolated_fail -eq 0 ]]; then
        _log "  → B: 全部通过 (符合预期)"
    else
        _log "  ${_C_RED}→ B: ${isolated_fail} 个失败 — 隔离框架有缺陷${_C_RESET}"
    fi

    # ── 恢复外层计数器 ──
    CASES=$s_CASES; PASSED=$s_PASSED; FAILED=$s_FAILED; SKIPPED=$s_SKIPPED
    _ASSERT_FAILED=$s_ASSERT

    # 判定
    if [[ "$polluted_ok" == true && $isolated_fail -eq 0 ]]; then
        # 把 B 的 3 个 PASS 计入外层
        CASES=$((CASES + 3)); PASSED=$((PASSED + 3))
        _log "✓ 回归用例通过: 无隔离制造假失败, 沙箱隔离修复了它"
        return 0
    else
        CASES=$((CASES + 1)); FAILED=$((FAILED + 1))
        printf '  %s✗ FAIL%s: 回归测试未达预期\n' "$_C_RED" "$_C_RESET" >&2
        return 1
    fi
}
