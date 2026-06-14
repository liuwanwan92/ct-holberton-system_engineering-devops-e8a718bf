#!/usr/bin/env bash
# config.sh — 全局常量，所有测试套件共享
# source 本文件后，以下变量均可用

# 仓库根目录（自动探测）
TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$TESTS_DIR/.." && pwd)"

# 执行超时（秒）
TEST_TIMEOUT="${TEST_TIMEOUT:-10}"

# 沙箱临时目录前缀
SANDBOX_PREFIX="${SANDBOX_PREFIX:-selftest}"

# CRLF 处理模式：strip（剥离后执行）| check（仅检测）| off（不处理）
CRLF_MODE="${CRLF_MODE:-strip}"

# 详细输出：0=静默 1=详细
VERBOSE="${VERBOSE:-0}"

# TAP 原始输出模式（供 prove 等工具消费）
TAP_RAW="${TAP_RAW:-0}"

# 颜色开关（自动检测终端）
if [[ -t 1 ]] && [[ "$TAP_RAW" != "1" ]]; then
    COLOR_ENABLED=1
else
    COLOR_ENABLED=0
fi

# 颜色定义
if [[ "$COLOR_ENABLED" -eq 1 ]]; then
    C_RED='\033[0;31m'
    C_GREEN='\033[0;32m'
    C_YELLOW='\033[0;33m'
    C_BLUE='\033[0;34m'
    C_RESET='\033[0m'
else
    C_RED=''
    C_GREEN=''
    C_YELLOW=''
    C_BLUE=''
    C_RESET=''
fi

# 全局计数器（由 tap.sh 管理）
_TAP_TEST_NUM=0
_TAP_PASS=0
_TAP_FAIL=0
_TAP_SKIP=0
_TAP_PLANNED=0

# 当前运行结果（由 script_runner.sh 设置）
RUN_STDOUT=""
RUN_STDERR=""
RUN_EXIT=0

# 当前沙箱路径（由 sandbox.sh 设置）
_SANDBOX_DIR=""
_SANDBOX_PREV_DIR=""
_SANDBOX_REGISTRY=()

# 当前 suite 标签
_CURRENT_SUITE=""
