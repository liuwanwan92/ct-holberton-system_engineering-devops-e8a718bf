#!/usr/bin/env bash
# script_runner.sh — 脚本执行封装（三种模式）
# 自动处理 CRLF 剥离、超时、输出捕获
# 依赖: config.sh, crlf.sh, sandbox.sh

# ──────────────────────────────────────────────
# 内部：准备可执行脚本（CRLF 剥离后的临时副本）
# ──────────────────────────────────────────────
_prepare_script() {
    local script_path="$1"

    # 如果是绝对路径，直接使用；否则相对于 REPO_ROOT
    local full_path
    if [[ "$script_path" == /* ]]; then
        full_path="$script_path"
    else
        full_path="$REPO_ROOT/$script_path"
    fi

    if [[ ! -f "$full_path" ]]; then
        echo "_prepare_script: 脚本不存在: $full_path" >&2
        return 1
    fi

    # 创建临时副本（CRLF 剥离）
    local tmp_script
    tmp_script="$(mktemp "${TMPDIR:-/tmp}/selftest_run_XXXXXX")"

    if [[ "$CRLF_MODE" == "strip" ]]; then
        crlf_strip "$full_path" > "$tmp_script"
    else
        cp "$full_path" "$tmp_script"
    fi

    chmod +x "$tmp_script"
    echo "$tmp_script"
}

# ──────────────────────────────────────────────
# 清理临时脚本
# ──────────────────────────────────────────────
_cleanup_tmp() {
    local tmp="$1"
    [[ -f "$tmp" ]] && rm -f "$tmp"
}

# ──────────────────────────────────────────────
# 模式 1：正常执行（run_script）
# 捕获 stdout/stderr/exit code
# 用法: run_script <repo_relative_path> [args...]
# 结果: RUN_STDOUT, RUN_STDERR, RUN_EXIT
# ──────────────────────────────────────────────
run_script() {
    local script_path="$1"
    shift

    local tmp_script
    tmp_script="$(_prepare_script "$script_path")" || {
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $script_path"
        RUN_EXIT=127
        return 1
    }

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    # 使用 timeout 防止挂起
    # 如果在沙箱中运行，cd 到沙箱目录再执行
    local _run_dir="${_SANDBOX_DIR:-$(pwd)}"
    if command -v timeout &>/dev/null; then
        (cd "$_run_dir" && timeout "$TEST_TIMEOUT" bash "$tmp_script" "$@") \
            > "$stdout_file" 2> "$stderr_file"
    else
        (cd "$_run_dir" && bash "$tmp_script" "$@") \
            > "$stdout_file" 2> "$stderr_file"
    fi
    RUN_EXIT=$?

    # 读取输出（剥离 stderr 中的 CR）
    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file"
    _cleanup_tmp "$tmp_script"

    return 0
}

# ──────────────────────────────────────────────
# 模式 2：管道输入执行（run_script_with_stdin）
# 用法: run_script_with_stdin <repo_relative_path> <stdin_data>
# 结果: RUN_STDOUT, RUN_STDERR, RUN_EXIT
# ──────────────────────────────────────────────
run_script_with_stdin() {
    local script_path="$1"
    local stdin_data="$2"

    local tmp_script
    tmp_script="$(_prepare_script "$script_path")" || {
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $script_path"
        RUN_EXIT=127
        return 1
    }

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    local _run_dir="${_SANDBOX_DIR:-$(pwd)}"
    local _pipe_exit
    printf '%s\n' "$stdin_data" | \
    (cd "$_run_dir" && {
        if command -v timeout &>/dev/null; then
            timeout "$TEST_TIMEOUT" bash "$tmp_script"
        else
            bash "$tmp_script"
        fi
    }) > "$stdout_file" 2> "$stderr_file"
    _pipe_exit=${PIPESTATUS[1]:-$?}
    RUN_EXIT=$_pipe_exit

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file"
    _cleanup_tmp "$tmp_script"

    return 0
}

# ──────────────────────────────────────────────
# 模式 2b：管道输入但 stdin_data 不含末尾换行
# 用法: run_script_with_stdin_raw <repo_relative_path> <stdin_data>
# ──────────────────────────────────────────────
run_script_with_stdin_raw() {
    local script_path="$1"
    local stdin_data="$2"

    local tmp_script
    tmp_script="$(_prepare_script "$script_path")" || {
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $script_path"
        RUN_EXIT=127
        return 1
    }

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    local _run_dir="${_SANDBOX_DIR:-$(pwd)}"
    local _pipe_exit
    printf '%s' "$stdin_data" | \
    (cd "$_run_dir" && {
        if command -v timeout &>/dev/null; then
            timeout "$TEST_TIMEOUT" bash "$tmp_script"
        else
            bash "$tmp_script"
        fi
    }) > "$stdout_file" 2> "$stderr_file"
    _pipe_exit=${PIPESTATUS[1]:-$?}
    RUN_EXIT=$_pipe_exit

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file"
    _cleanup_tmp "$tmp_script"

    return 0
}

# ──────────────────────────────────────────────
# 模式 3：source 执行（run_script_sourced）
# 在 subshell 中 source 脚本，检查变量/alias 效果
# 用法: run_script_sourced <repo_relative_path>
# 结果: RUN_STDOUT, RUN_STDERR, RUN_EXIT
#
# 注意：alias 在 subshell 中设置后不影响父 shell
# 此模式用于检测 source 后的变量值/alias 定义
# ──────────────────────────────────────────────
run_script_sourced() {
    local script_path="$1"

    local tmp_script
    tmp_script="$(_prepare_script "$script_path")" || {
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $script_path"
        RUN_EXIT=127
        return 1
    }

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    # 在 subshell 中 source + 输出所有变量和 alias
    (
        # 允许 alias 扩展
        shopt -s expand_aliases 2>/dev/null
        source "$tmp_script" 2>/dev/null
        # 输出所有已定义的 alias
        alias 2>/dev/null
        # 输出所有已设置的变量（排除内置）
        declare -p 2>/dev/null | grep -v '^declare -[a-z]* \(BASH\|FUNCNAME\|GROUPS\|DIRSTACK\|PIPESTATUS\|EUID\|UID\|SECONDS\|RANDOM\|LINENO\|COMP_\|_=\)'
    ) > "$stdout_file" 2> "$stderr_file"
    RUN_EXIT=$?

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file"
    _cleanup_tmp "$tmp_script"

    return 0
}

# ──────────────────────────────────────────────
# 模式 4：带环境变量注入执行
# 用法: run_script_env <repo_relative_path> "VAR1=val1" "VAR2=val2" ...
# 结果: RUN_STDOUT, RUN_STDERR, RUN_EXIT
# ──────────────────────────────────────────────
run_script_env() {
    local script_path="$1"
    shift

    local tmp_script
    tmp_script="$(_prepare_script "$script_path")" || {
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $script_path"
        RUN_EXIT=127
        return 1
    }

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    # 在设置了环境变量的 subshell 中运行
    local _run_dir="${_SANDBOX_DIR:-$(pwd)}"
    (
        cd "$_run_dir"
        for env_pair in "$@"; do
            export "$env_pair"
        done
        if command -v timeout &>/dev/null; then
            timeout "$TEST_TIMEOUT" bash "$tmp_script"
        else
            bash "$tmp_script"
        fi
    ) > "$stdout_file" 2> "$stderr_file"
    RUN_EXIT=$?

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file"
    _cleanup_tmp "$tmp_script"

    return 0
}

# ──────────────────────────────────────────────
# 模式 5：Ruby 脚本执行（通过 ARGV[0] 传参）
# 用法: run_ruby_script <repo_relative_path> <arg>
# 结果: RUN_STDOUT, RUN_STDERR, RUN_EXIT
# ──────────────────────────────────────────────
run_ruby_script() {
    local script_path="$1"
    local arg="$2"

    local full_path
    if [[ "$script_path" == /* ]]; then
        full_path="$script_path"
    else
        full_path="$REPO_ROOT/$script_path"
    fi

    if [[ ! -f "$full_path" ]]; then
        RUN_STDOUT=""
        RUN_STDERR="脚本不存在: $full_path"
        RUN_EXIT=127
        return 1
    fi

    local tmp_script
    tmp_script="$(mktemp "${TMPDIR:-/tmp}/selftest_ruby_XXXXXX.rb")"

    if [[ "$CRLF_MODE" == "strip" ]]; then
        crlf_strip "$full_path" > "$tmp_script"
    else
        cp "$full_path" "$tmp_script"
    fi

    local stdout_file stderr_file
    stdout_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stdout_XXXXXX")"
    stderr_file="$(mktemp "${TMPDIR:-/tmp}/selftest_stderr_XXXXXX")"

    if command -v timeout &>/dev/null; then
        timeout "$TEST_TIMEOUT" ruby "$tmp_script" "$arg" \
            > "$stdout_file" 2> "$stderr_file"
    else
        ruby "$tmp_script" "$arg" \
            > "$stdout_file" 2> "$stderr_file"
    fi
    RUN_EXIT=$?

    RUN_STDOUT="$(cat "$stdout_file")"
    RUN_STDERR="$(tr -d '\r' < "$stderr_file")"

    rm -f "$stdout_file" "$stderr_file" "$tmp_script"

    return 0
}
