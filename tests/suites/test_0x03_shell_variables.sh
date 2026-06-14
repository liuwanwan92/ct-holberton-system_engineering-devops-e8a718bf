#!/usr/bin/env bash
# test_0x03_shell_variables.sh — 0x03-shell_variables_expansions 测试套件
# 覆盖: 别名、环境变量、算术、ROT13、编码转换

SUITE_DIR="0x03-shell_variables_expansions"
SUITE_LABEL="0x03"

# ═══════════════════════════════════════════
# 0-alias: alias ls="rm *" (危险！)
# ═══════════════════════════════════════════
test_0_alias() {
    # 在 subshell 中 source，绝不影响当前 shell
    run_script_sourced "$SUITE_DIR/0-alias"
    assert_exit 0 "[$SUITE_LABEL] 0-alias: exit 0"

    # 检查 alias 输出中是否包含 ls='rm *'
    if echo "$RUN_STDOUT" | grep -q "ls="; then
        ok "[$SUITE_LABEL] 0-alias: alias ls defined (in subshell only)"
    else
        not_ok "[$SUITE_LABEL] 0-alias: alias ls defined (in subshell only)" "output: $RUN_STDOUT"
    fi
}

# ═══════════════════════════════════════════
# 1-hello_you: echo hello $USER
# ═══════════════════════════════════════════
test_1_hello_you() {
    # 注入 USER 环境变量（MSYS2 下可能未设置）
    local test_user="${USER:-$(whoami)}"
    run_script_env "$SUITE_DIR/1-hello_you" "USER=$test_user"
    assert_output_contains "hello" "[$SUITE_LABEL] 1-hello_you: output contains hello"
    assert_output_contains "$test_user" "[$SUITE_LABEL] 1-hello_you: output contains username"
    assert_exit 0 "[$SUITE_LABEL] 1-hello_you: exit 0"
}

# ═══════════════════════════════════════════
# 2-path: export PATH=$PATH:/action
# ═══════════════════════════════════════════
test_2_path() {
    # 此脚本仅修改 subshell 的 PATH，无可见输出
    run_script "$SUITE_DIR/2-path"
    assert_exit 0 "[$SUITE_LABEL] 2-path: exit 0 (modifies subshell PATH only)"

    # 通过 source 验证效果
    run_script_sourced "$SUITE_DIR/2-path"
    if echo "$RUN_STDOUT" | grep -q "/action"; then
        ok "[$SUITE_LABEL] 2-path: PATH contains /action"
    else
        not_ok "[$SUITE_LABEL] 2-path: PATH contains /action" "PATH output does not contain /action"
    fi
}

# ═══════════════════════════════════════════
# 3-paths: echo $PATH | tr | wc -l
# ═══════════════════════════════════════════
test_3_paths() {
    run_script "$SUITE_DIR/3-paths"
    if [[ "$RUN_STDOUT" =~ ^[0-9]+$ ]] && [[ "$RUN_STDOUT" -gt 0 ]]; then
        ok "[$SUITE_LABEL] 3-paths: returns path count ($RUN_STDOUT)"
    else
        not_ok "[$SUITE_LABEL] 3-paths: returns path count" "output: $RUN_STDOUT"
    fi
    assert_exit 0 "[$SUITE_LABEL] 3-paths: exit 0"
}

# ═══════════════════════════════════════════
# 4-global_variables: printenv
# ═══════════════════════════════════════════
test_4_global_variables() {
    run_script "$SUITE_DIR/4-global_variables"
    assert_output_contains "PATH=" "[$SUITE_LABEL] 4-global_variables: output contains PATH"
    assert_exit 0 "[$SUITE_LABEL] 4-global_variables: exit 0"
}

# ═══════════════════════════════════════════
# 5-local_variables: set
# ═══════════════════════════════════════════
test_5_local_variables() {
    run_script "$SUITE_DIR/5-local_variables"
    # set 输出很长，仅验证非空
    if [[ -n "$RUN_STDOUT" ]]; then
        ok "[$SUITE_LABEL] 5-local_variables: produces output"
    else
        not_ok "[$SUITE_LABEL] 5-local_variables: produces output" "empty output"
    fi
    assert_exit 0 "[$SUITE_LABEL] 5-local_variables: exit 0"
}

# ═══════════════════════════════════════════
# 6-create_local_variable: BETTY="Holberton"
# ═══════════════════════════════════════════
test_6_create_local_variable() {
    run_script "$SUITE_DIR/6-create_local_variable"
    assert_exit 0 "[$SUITE_LABEL] 6-create_local_variable: exit 0 (no output, subshell only)"
}

# ═══════════════════════════════════════════
# 7-create_global_variable: export HOLBERTON="Betty"
# ═══════════════════════════════════════════
test_7_create_global_variable() {
    run_script "$SUITE_DIR/7-create_global_variable"
    assert_exit 0 "[$SUITE_LABEL] 7-create_global_variable: exit 0 (no output, subshell only)"
}

# ═══════════════════════════════════════════
# 8-true_knowledge: echo $((128 + $TRUEKNOWLEDGE))
# ═══════════════════════════════════════════
test_8_true_knowledge() {
    run_script_env "$SUITE_DIR/8-true_knowledge" "TRUEKNOWLEDGE=42"
    assert_output_eq "170" "[$SUITE_LABEL] 8-true_knowledge: 128 + 42 = 170"
    assert_exit 0 "[$SUITE_LABEL] 8-true_knowledge: exit 0"
}

# ═══════════════════════════════════════════
# 9-divide_and_rule: echo $(($POWER / $DIVIDE))
# ═══════════════════════════════════════════
test_9_divide_and_rule() {
    # 正常情况
    run_script_env "$SUITE_DIR/9-divide_and_rule" "POWER=126" "DIVIDE=3"
    assert_output_eq "42" "[$SUITE_LABEL] 9-divide_and_rule: 126 / 3 = 42"
    assert_exit 0 "[$SUITE_LABEL] 9-divide_and_rule: exit 0"

    # 除零情况
    run_script_env "$SUITE_DIR/9-divide_and_rule" "POWER=126" "DIVIDE=0"
    if [[ "$RUN_EXIT" -ne 0 ]] || echo "$RUN_STDERR" | grep -qi "division by zero"; then
        ok "[$SUITE_LABEL] 9-divide_and_rule: handles division by zero"
    else
        not_ok "[$SUITE_LABEL] 9-divide_and_rule: handles division by zero" "no error on DIVIDE=0"
    fi
}

# ═══════════════════════════════════════════
# 10-love_exponent_breath: echo $((BREATH**LOVE))
# ═══════════════════════════════════════════
test_10_love_exponent() {
    run_script_env "$SUITE_DIR/10-love_exponent_breath" "BREATH=2" "LOVE=3"
    assert_output_eq "8" "[$SUITE_LABEL] 10-love_exponent_breath: 2 ** 3 = 8"
    assert_exit 0 "[$SUITE_LABEL] 10-love_exponent_breath: exit 0"
}

# ═══════════════════════════════════════════
# 11-binary_to_decimal: echo $((2#$BINARY))
# ═══════════════════════════════════════════
test_11_binary_to_decimal() {
    run_script_env "$SUITE_DIR/11-binary_to_decimal" "BINARY=10100111001"
    assert_output_eq "1337" "[$SUITE_LABEL] 11-binary_to_decimal: 2#10100111001 = 1337"
    assert_exit 0 "[$SUITE_LABEL] 11-binary_to_decimal: exit 0"
}

# ═══════════════════════════════════════════
# 12-combinations: {a..z}{a..z} | grep -v "oo"
# ═══════════════════════════════════════════
test_12_combinations() {
    run_script "$SUITE_DIR/12-combinations"
    # 应有 26*26 - 1(oo) = 675 行
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 675 ]]; then
        ok "[$SUITE_LABEL] 12-combinations: 675 lines (676 - oo)"
    else
        not_ok "[$SUITE_LABEL] 12-combinations: 675 lines" "got $line_count"
    fi
    # 不应包含 oo
    if echo "$RUN_STDOUT" | grep -q "^oo$"; then
        not_ok "[$SUITE_LABEL] 12-combinations: excludes oo" "oo found in output"
    else
        ok "[$SUITE_LABEL] 12-combinations: excludes oo"
    fi
    assert_exit 0 "[$SUITE_LABEL] 12-combinations: exit 0"
}

# ═══════════════════════════════════════════
# 13-print_float: printf '%.2f\n' $NUM
# ═══════════════════════════════════════════
test_13_print_float() {
    run_script_env "$SUITE_DIR/13-print_float" "NUM=3.14159"
    assert_output_eq "3.14" "[$SUITE_LABEL] 13-print_float: 3.14159 → 3.14"
    assert_exit 0 "[$SUITE_LABEL] 13-print_float: exit 0"
}

# ═══════════════════════════════════════════
# 14-decimal_to_hexadecimal: printf '%x\n' $DECIMAL
# ═══════════════════════════════════════════
test_14_decimal_to_hex() {
    run_script_env "$SUITE_DIR/14-decimal_to_hexadecimal" "DECIMAL=255"
    assert_output_eq "ff" "[$SUITE_LABEL] 14-decimal_to_hexadecimal: 255 → ff"
    assert_exit 0 "[$SUITE_LABEL] 14-decimal_to_hexadecimal: exit 0"
}

# ═══════════════════════════════════════════
# 100-rot13: tr ROT13 (stdin)
# ═══════════════════════════════════════════
test_100_rot13() {
    run_script_with_stdin "$SUITE_DIR/100-rot13" "Hello World"
    assert_output_eq "Uryyb Jbeyq" "[$SUITE_LABEL] 100-rot13: Hello World → Uryyb Jbeyq"
    assert_exit 0 "[$SUITE_LABEL] 100-rot13: exit 0"
}

# ═══════════════════════════════════════════
# 101-odd: paste - - | cut -f1 (stdin)
# ═══════════════════════════════════════════
test_101_odd() {
    run_script_with_stdin "$SUITE_DIR/101-odd" "line1
line2
line3
line4
line5
line6"
    assert_output_eq "line1
line3
line5" "[$SUITE_LABEL] 101-odd: outputs odd lines (1,3,5)"
    assert_exit 0 "[$SUITE_LABEL] 101-odd: exit 0"
}

# ═══════════════════════════════════════════
# 102-water_and_stir: 复杂 base-5 编码
# ═══════════════════════════════════════════
test_102_water_and_stir() {
    run_script_env "$SUITE_DIR/102-water_and_stir" "WATER=water" "STIR=stir"
    # 结果依赖 tr 映射，验证非空输出
    if [[ -n "$RUN_STDOUT" ]]; then
        ok "[$SUITE_LABEL] 102-water_and_stir: produces output ($RUN_STDOUT)"
    else
        not_ok "[$SUITE_LABEL] 102-water_and_stir: produces output" "empty output"
    fi
    assert_exit 0 "[$SUITE_LABEL] 102-water_and_stir: exit 0"
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x03() {
    set_suite "0x03-shell_variables_expansions"

    test_0_alias
    test_1_hello_you
    test_2_path
    test_3_paths
    test_4_global_variables
    test_5_local_variables
    test_6_create_local_variable
    test_7_create_global_variable
    test_8_true_knowledge
    test_9_divide_and_rule
    test_10_love_exponent
    test_11_binary_to_decimal
    test_12_combinations
    test_13_print_float
    test_14_decimal_to_hex
    test_100_rot13
    test_101_odd
    test_102_water_and_stir
}
