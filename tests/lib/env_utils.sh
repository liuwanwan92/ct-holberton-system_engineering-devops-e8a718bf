#!/usr/bin/env bash
# env_utils.sh — 环境变量注入映射表
# 按脚本名查找所需环境变量，自动注入
# 依赖: config.sh

# 脚本 → 所需环境变量 映射表
declare -A SCRIPT_ENV_VARS=(
    # 0x03-shell_variables_expansions
    ["1-hello_you"]=""                              # 使用系统 $USER
    ["8-true_knowledge"]="TRUEKNOWLEDGE=42"
    ["9-divide_and_rule"]="POWER=126 DIVIDE=3"
    ["10-love_exponent_breath"]="BREATH=2 LOVE=3"
    ["11-binary_to_decimal"]="BINARY=10100111001"
    ["13-print_float"]="NUM=3.14159"
    ["14-decimal_to_hexadecimal"]="DECIMAL=255"
    ["102-water_and_stir"]="WATER=water STIR=stir"
)

# 脚本 → 期望输出 映射表（用于快速验证）
declare -A SCRIPT_EXPECTED_OUTPUT=(
    # 0x00-shell_basics（纯输出类）
    ["0-current_working_directory"]="__DYNAMIC__"    # 依赖 pwd
    ["1-listit"]="__DYNAMIC__"                       # 依赖 ls

    # 0x02-shell_redirections（纯输出类）
    ["0-hello_world"]="Hello, World"
    ["1-confused_smiley"]="\"(Ôo)'"

    # 0x03-shell_variables_expansions（环境变量类）
    ["8-true_knowledge"]="170"                       # 128 + 42
    ["9-divide_and_rule"]="42"                       # 126 / 3
    ["10-love_exponent_breath"]="8"                  # 2 ** 3
    ["11-binary_to_decimal"]="1337"                  # 2#10100111001
    ["13-print_float"]="3.14"                        # printf %.2f 3.14159
    ["14-decimal_to_hexadecimal"]="ff"               # printf %x 255

    # 0x04-loops（纯输出类）
    ["1-for_holberton_school"]="__MULTILINE__"       # 10 行 "Holberton School"
    ["2-while_holberton_school"]="__MULTILINE__"
    ["3-until_holberton_school"]="__MULTILINE__"
)

# 根据脚本名注入环境变量
# 用法: inject_env_for <script_basename>
# 效果: export 对应的环境变量
inject_env_for() {
    local script_name="$1"
    local env_spec="${SCRIPT_ENV_VARS[$script_name]:-}"

    if [[ -z "$env_spec" ]]; then
        return 0
    fi

    # 解析 "VAR1=val1 VAR2=val2" 格式
    for pair in $env_spec; do
        export "$pair"
    done
}

# 获取脚本的期望输出（如有）
# 用法: get_expected_output <script_basename>
# 返回: 期望的输出字符串，或空字符串
get_expected_output() {
    local script_name="$1"
    echo "${SCRIPT_EXPECTED_OUTPUT[$script_name]:-}"
}

# 构建环境变量参数数组（用于 run_script_env）
# 用法: build_env_args <script_basename>
# 输出: 空格分隔的 VAR=val 对（可作为 run_script_env 参数）
build_env_args() {
    local script_name="$1"
    local env_spec="${SCRIPT_ENV_VARS[$script_name]:-}"
    echo "$env_spec"
}
