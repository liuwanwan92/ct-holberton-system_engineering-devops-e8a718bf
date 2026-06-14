#!/usr/bin/env bash
# assert.sh — 断言函数集（17 个）
# 依赖: config.sh, tap.sh

# ═══════════════════════════════════════════
# 内部辅助
# ═══════════════════════════════════════════

# 检测平台是否支持符号链接（对普通文件）
_platform_supports_symlinks() {
    if [[ -n "${_SYMLINK_SUPPORT:-}" ]]; then
        [[ "$_SYMLINK_SUPPORT" == "1" ]]
        return
    fi
    local test_dir test_src test_link
    test_dir="$(mktemp -d "${TMPDIR:-/tmp}/symtest_XXXXXX")"
    test_src="$test_dir/src"
    test_link="$test_dir/link"
    echo "test" > "$test_src"
    if ln -s "$test_src" "$test_link" 2>/dev/null && [[ -L "$test_link" ]]; then
        rm -rf "$test_dir"
        _SYMLINK_SUPPORT=1
        return 0
    fi
    rm -rf "$test_dir"
    _SYMLINK_SUPPORT=0
    return 1
}

# 检测平台是否支持 POSIX 权限（Windows/MSYS2 不支持）
_platform_supports_chmod() {
    if [[ -n "${_CHMOD_SUPPORT:-}" ]]; then
        [[ "$_CHMOD_SUPPORT" == "1" ]]
        return
    fi
    local test_file
    test_file="$(mktemp "${TMPDIR:-/tmp}/chmodtest_XXXXXX")"
    chmod 753 "$test_file" 2>/dev/null
    local actual
    actual="$(stat -c '%a' "$test_file" 2>/dev/null || stat -f '%Lp' "$test_file" 2>/dev/null)"
    rm -f "$test_file"
    if [[ "$actual" == "753" ]]; then
        _CHMOD_SUPPORT=1
        return 0
    fi
    _CHMOD_SUPPORT=0
    return 1
}

# ═══════════════════════════════════════════
# 输出断言
# ═══════════════════════════════════════════

# stdout 精确匹配
assert_output_eq() {
    local expected="$1"
    local desc="$2"
    if [[ "$RUN_STDOUT" == "$expected" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "expected: $(printf '%q' "$expected")
actual:   $(printf '%q' "$RUN_STDOUT")
exit:     $RUN_EXIT"
    fi
}

# stdout 包含子串
assert_output_contains() {
    local substring="$1"
    local desc="$2"
    if [[ "$RUN_STDOUT" == *"$substring"* ]]; then
        ok "$desc"
    else
        not_ok "$desc" "expected to contain: $(printf '%q' "$substring")
actual:   $(printf '%q' "$RUN_STDOUT")"
    fi
}

# stdout 匹配正则
assert_output_matches() {
    local regex="$1"
    local desc="$2"
    if [[ "$RUN_STDOUT" =~ $regex ]]; then
        ok "$desc"
    else
        not_ok "$desc" "expected to match regex: $regex
actual:   $(printf '%q' "$RUN_STDOUT")"
    fi
}

# exit code 匹配
assert_exit() {
    local expected="$1"
    local desc="$2"
    if [[ "$RUN_EXIT" -eq "$expected" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "expected exit: $expected
actual exit:   $RUN_EXIT
stderr:        $RUN_STDERR"
    fi
}

# stderr 为空
assert_no_stderr() {
    local desc="$1"
    if [[ -z "$RUN_STDERR" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "expected no stderr
actual stderr: $(printf '%q' "$RUN_STDERR")"
    fi
}

# ═══════════════════════════════════════════
# 文件系统断言
# ═══════════════════════════════════════════

# 文件存在
assert_file_exists() {
    local path="$1"
    local desc="$2"
    if [[ -f "$path" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "file does not exist: $path"
    fi
}

# 文件不存在
assert_file_not_exists() {
    local path="$1"
    local desc="$2"
    if [[ ! -f "$path" ]] && [[ ! -e "$path" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "file still exists: $path"
    fi
}

# 目录存在
assert_dir_exists() {
    local path="$1"
    local desc="$2"
    if [[ -d "$path" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "directory does not exist: $path"
    fi
}

# 文件内容匹配
assert_file_content() {
    local path="$1"
    local expected="$2"
    local desc="$3"
    if [[ ! -f "$path" ]]; then
        not_ok "$desc" "file does not exist: $path"
        return
    fi
    local actual
    actual="$(cat "$path")"
    if [[ "$actual" == "$expected" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "file: $path
expected content: $(printf '%q' "$expected")
actual content:   $(printf '%q' "$actual")"
    fi
}

# 权限匹配（八进制数字，如 755）
assert_permissions() {
    local path="$1"
    local expected_mode="$2"
    local desc="$3"
    if [[ ! -e "$path" ]]; then
        not_ok "$desc" "file does not exist: $path"
        return
    fi
    if ! _platform_supports_chmod; then
        skip "$desc" "平台不支持 POSIX 权限 (Windows/MSYS2)"
        return
    fi
    local actual_mode
    actual_mode="$(stat -c '%a' "$path" 2>/dev/null || stat -f '%Lp' "$path" 2>/dev/null)"
    if [[ "$actual_mode" == "$expected_mode" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "path: $path
expected permissions: $expected_mode
actual permissions:   $actual_mode"
    fi
}

# 属主匹配（需 root，否则 SKIP）
assert_owner() {
    local path="$1"
    local expected_owner="$2"
    local desc="$3"
    if [[ ! -e "$path" ]]; then
        not_ok "$desc" "file does not exist: $path"
        return
    fi
    if [[ "$(id -u)" -ne 0 ]]; then
        skip "$desc" "需要 root 权限验证属主"
        return
    fi
    local actual_owner
    actual_owner="$(stat -c '%U:%G' "$path" 2>/dev/null || stat -f '%Su:%Sg' "$path" 2>/dev/null)"
    if [[ "$actual_owner" == "$expected_owner" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "path: $path
expected owner: $expected_owner
actual owner:   $actual_owner"
    fi
}

# 符号链接指向正确
assert_symlink() {
    local path="$1"
    local expected_target="$2"
    local desc="$3"

    # 先检查平台是否支持符号链接
    if ! _platform_supports_symlinks; then
        skip "$desc" "平台不支持符号链接 (Windows/MSYS2)"
        return
    fi

    if [[ ! -L "$path" ]]; then
        not_ok "$desc" "not a symlink: $path"
        return
    fi
    local actual_target
    actual_target="$(readlink "$path")"
    if [[ "$actual_target" == "$expected_target" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "symlink: $path
expected target: $expected_target
actual target:   $actual_target"
    fi
}

# 文件为空
assert_file_empty() {
    local path="$1"
    local desc="$2"
    if [[ ! -f "$path" ]]; then
        not_ok "$desc" "file does not exist: $path"
        return
    fi
    if [[ ! -s "$path" ]]; then
        ok "$desc"
    else
        local size
        size="$(wc -c < "$path")"
        not_ok "$desc" "file is not empty: $path ($size bytes)"
    fi
}

# ═══════════════════════════════════════════
# 幂等性断言
# ═══════════════════════════════════════════

# 二次执行 exit=0 且 stdout 一致
# 前置：已执行过一次 run_script，结果保存在 RUN_STDOUT / RUN_EXIT
# 用法：先 run_script → assert_idempotent
assert_idempotent() {
    local script_path="$1"
    local desc="$2"
    shift 2
    local extra_args=("$@")

    local first_stdout="$RUN_STDOUT"
    local first_exit="$RUN_EXIT"

    # 第二次执行
    run_script "$script_path" "${extra_args[@]}"

    if [[ "$RUN_EXIT" -eq 0 ]] && [[ "$first_exit" -eq 0 ]] && [[ "$RUN_STDOUT" == "$first_stdout" ]]; then
        ok "$desc"
    else
        not_ok "$desc" "idempotency failure:
  run 1 exit: $first_exit  stdout: $(printf '%q' "$first_stdout")
  run 2 exit: $RUN_EXIT  stdout: $(printf '%q' "$RUN_STDOUT")
  category: script_bug (non-idempotent)"
    fi
}

# 二次执行后文件系统快照不变
# 用法：snapshot_before=$(sandbox_snapshot) → run_script → assert_idempotent_side_effects "$snapshot_before"
assert_idempotent_side_effects() {
    local snapshot_before="$1"
    local desc="$2"

    local snapshot_after
    snapshot_after="$(sandbox_snapshot)"

    if [[ "$snapshot_before" == "$snapshot_after" ]]; then
        ok "$desc"
    else
        # 计算 diff
        local diff_output
        diff_output="$(diff <(echo "$snapshot_before") <(echo "$snapshot_after") | head -20)"
        not_ok "$desc" "side effects differ after 2nd run:
$diff_output
category: script_bug (non-idempotent side effects)"
    fi
}

# ═══════════════════════════════════════════
# 诊断分类断言
# ═══════════════════════════════════════════

# 标记为环境问题
assert_env_failure() {
    local desc="$1"
    local detail="$2"
    not_ok "$desc" "category: environment_failure
detail: $detail
hint: 缺少必要工具、权限或系统资源"
}

# 标记为脚本问题
assert_script_failure() {
    local desc="$1"
    local detail="$2"
    not_ok "$desc" "category: script_bug
detail: $detail
hint: 脚本自身逻辑问题，需修复脚本"
}
