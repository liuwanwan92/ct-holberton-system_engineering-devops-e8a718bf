#!/usr/bin/env bash
# tests/test_shell_variables.sh — 0x03-shell_variables_expansions 验收用例
#
# 环境变量算术 (8–11, 13–14) 可通过设置 env 精确验证;
# alias / export 只影响当前 shell, 用退出码 + 语法检查.

test_shell_variables() {
    local D="0x03-shell_variables_expansions"

    # ── 0: alias ls="rm *" ──────────────────────────────────────────────────
    # alias 定义只在交互式 shell 生效; 子 shell 中仅验证语法正确 + 退出码.
    start_case "${D}/0 — alias 定义" "${D}/0-alias"
    run_script
    assert_exit_code 0
    end_case

    # ── 1: echo hello $USER ─────────────────────────────────────────────────
    # 脚本用 $USER; 某些环境 (MSYS2) 下 $USER 未设置, 用 whoami 兜底.
    start_case "${D}/1 — echo hello \$USER" "${D}/1-hello_you"
    USER="${USER:-$(whoami)}" run_script
    assert_exit_code 0
    assert_output_contains "hello"
    assert_output_contains "${USER:-$(whoami)}"
    end_case

    # ── 2: export PATH=...:/action ──────────────────────────────────────────
    start_case "${D}/2 — export PATH 追加 /action" "${D}/2-path"
    run_script
    assert_exit_code 0
    end_case

    # ── 3: echo $PATH | tr … | wc -l ────────────────────────────────────────
    start_case "${D}/3 — PATH 条目计数" "${D}/3-paths"
    run_script
    assert_exit_code 0
    # 输出应为正整数
    if [[ "$_CURRENT_STDOUT" =~ ^[0-9]+$ && "$_CURRENT_STDOUT" -gt 0 ]]; then
        _log "  ✓ PATH 条目数 = ${_CURRENT_STDOUT}"
    else
        _ASSERT_FAILED=1; _log "  ✗ PATH 计数异常: ${_CURRENT_STDOUT}"
    fi
    end_case

    # ── 4: printenv ─────────────────────────────────────────────────────────
    start_case "${D}/4 — printenv" "${D}/4-global_variables"
    run_script
    assert_exit_code 0
    assert_output_contains "PATH"
    assert_output_contains "HOME"
    end_case

    # ── 8: echo $(( 128 + TRUEKNOWLEDGE )) ──────────────────────────────────
    start_case "${D}/8 — 128 + TRUEKNOWLEDGE" "${D}/8-true_knowledge"
    TRUEKNOWLEDGE=256 run_script
    assert_exit_code 0
    assert_output_equals "384"
    end_case

    # ── 9: echo $(( POWER / DIVIDE )) ───────────────────────────────────────
    start_case "${D}/9 — POWER / DIVIDE" "${D}/9-divide_and_rule"
    POWER=128 DIVIDE=4 run_script
    assert_exit_code 0
    assert_output_equals "32"
    end_case

    # ── 10: echo $(( BREATH ** LOVE )) ──────────────────────────────────────
    start_case "${D}/10 — BREATH ** LOVE" "${D}/10-love_exponent_breath"
    BREATH=2 LOVE=10 run_script
    assert_exit_code 0
    assert_output_equals "1024"
    end_case

    # ── 11: echo $(( 2#BINARY )) ────────────────────────────────────────────
    start_case "${D}/11 — 二进制转十进制" "${D}/11-binary_to_decimal"
    BINARY=1010 run_script
    assert_exit_code 0
    assert_output_equals "10"
    end_case

    # ── 12: {a..z}{a..z} | grep -v "oo" ─────────────────────────────────────
    start_case "${D}/12 — aa..zz 排除 oo" "${D}/12-combinations"
    run_script
    assert_exit_code 0
    # 输出不应包含 oo
    if printf '%s' "$_CURRENT_STDOUT" | grep -q "^oo$"; then
        _ASSERT_FAILED=1; _log "  ✗ 输出不应包含 oo"
    else
        _log "  ✓ 输出不含 oo"
    fi
    # 应包含 aa
    assert_output_contains "aa"
    assert_output_contains "zz"
    end_case

    # ── 13: printf '%.2f\n' $NUM ────────────────────────────────────────────
    start_case "${D}/13 — printf 浮点" "${D}/13-print_float"
    NUM=3.14159 run_script
    assert_exit_code 0
    assert_output_equals "3.14"
    end_case

    # ── 14: printf '%x\n' $DECIMAL ──────────────────────────────────────────
    start_case "${D}/14 — 十进制转十六进制" "${D}/14-decimal_to_hexadecimal"
    DECIMAL=255 run_script
    assert_exit_code 0
    assert_output_equals "ff"
    end_case

    # ── 需要特殊环境的脚本 — skip ──────────────────────────────────────────
    start_case "${D}/5 — set (本地变量)" "${D}/5-local_variables"
    skip_case "set 输出量极大且随环境变化, 无法稳定比较"

    start_case "${D}/6 — BETTY=Holberton" "${D}/6-create_local_variable"
    skip_case "局部变量在子 shell 里无法外部验证"

    start_case "${D}/7 — export HOLBERTON=Betty" "${D}/7-create_global_variable"
    skip_case "export 在子 shell 里无法外部验证"

    start_case "${D}/100 — rot13" "${D}/100-rot13"
    skip_case "依赖 tr + stdin, 输入来源不确定"

    start_case "${D}/101 — odd" "${D}/101-odd"
    skip_case "依赖 awk + stdin, 输入来源不确定"

    start_case "${D}/102 — water_and_stir" "${D}/102-water_and_stir"
    skip_case "自定义进制运算, 依赖 WATER/STIR 变量含义不明确"
}
