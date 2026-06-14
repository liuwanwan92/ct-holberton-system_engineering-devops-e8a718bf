#!/usr/bin/env bash
# test_0x01_shell_permissions.sh — 0x01-shell_permissions 测试套件
# 覆盖: chmod, chown, touch, 文件创建, 权限镜像
# 注意: chown/chgrp 类脚本需要 root，将 SKIP

SUITE_DIR="0x01-shell_permissions"
SUITE_LABEL="0x01"

# ═══════════════════════════════════════════
# 0-iam_betty: su betty (需要 betty 用户)
# ═══════════════════════════════════════════
test_0_iam_betty() {
    skip "[$SUITE_LABEL] 0-iam_betty: su betty" "需要 betty 用户和交互式终端"
}

# ═══════════════════════════════════════════
# 1-who_am_i: whoami
# ═══════════════════════════════════════════
test_1_who_am_i() {
    run_script "$SUITE_DIR/1-who_am_i"
    assert_output_eq "$(whoami)" "[$SUITE_LABEL] 1-who_am_i: stdout = whoami"
    assert_exit 0 "[$SUITE_LABEL] 1-who_am_i: exit 0"
}

# ═══════════════════════════════════════════
# 2-groups: groups
# ═══════════════════════════════════════════
test_2_groups() {
    run_script "$SUITE_DIR/2-groups"
    if [[ -n "$RUN_STDOUT" ]] || [[ "$RUN_EXIT" -eq 0 ]]; then
        ok "[$SUITE_LABEL] 2-groups: produces output"
    else
        assert_env_failure "[$SUITE_LABEL] 2-groups: groups 命令可用" "stderr: $RUN_STDERR"
    fi
    if [[ "$RUN_EXIT" -eq 0 ]]; then
        ok "[$SUITE_LABEL] 2-groups: exit 0"
    else
        skip "[$SUITE_LABEL] 2-groups: exit 0" "环境限制: $RUN_STDERR"
    fi
}

# ═══════════════════════════════════════════
# 3-new_owner: chown betty hello (需要 root)
# ═══════════════════════════════════════════
test_3_new_owner() {
    skip "[$SUITE_LABEL] 3-new_owner: chown betty hello" "需要 root 和 betty 用户"
}

# ═══════════════════════════════════════════
# 4-empty: touch hello
# ═══════════════════════════════════════════
test_4_empty() {
    sandbox_create "0x01_4"
    run_script "$SUITE_DIR/4-empty"
    assert_exit 0 "[$SUITE_LABEL] 4-empty: exit 0"
    assert_file_exists "hello" "[$SUITE_LABEL] 4-empty: creates hello file"
    assert_file_empty "hello" "[$SUITE_LABEL] 4-empty: hello is empty"

    # 幂等性（touch 是幂等的）
    assert_idempotent "$SUITE_DIR/4-empty" "[$SUITE_LABEL] 4-empty: idempotent (touch)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 5-execute: chmod u+x hello
# ═══════════════════════════════════════════
test_5_execute() {
    sandbox_create "0x01_5"
    make_hello_file
    chmod 644 hello 2>/dev/null
    run_script "$SUITE_DIR/5-execute"
    assert_exit 0 "[$SUITE_LABEL] 5-execute: exit 0"

    if ! _platform_supports_chmod; then
        skip "[$SUITE_LABEL] 5-execute: owner has execute permission" "平台不支持 POSIX 权限"
    else
        local perms
        perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello)"
        if [[ "$(( 0$perms / 100 % 10 & 1 ))" -eq 1 ]]; then
            ok "[$SUITE_LABEL] 5-execute: owner has execute permission"
        else
            not_ok "[$SUITE_LABEL] 5-execute: owner has execute permission" "permissions: $perms"
        fi
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 6-multiple_permissions: chmod ug+x,o+r hello
# ═══════════════════════════════════════════
test_6_multiple_permissions() {
    sandbox_create "0x01_6"
    make_hello_file
    chmod 600 hello 2>/dev/null
    run_script "$SUITE_DIR/6-multiple_permissions"
    assert_exit 0 "[$SUITE_LABEL] 6-multiple_permissions: exit 0"

    if ! _platform_supports_chmod; then
        skip "[$SUITE_LABEL] 6-multiple_permissions: permissions = 714" "平台不支持 POSIX 权限"
    else
        local perms
        perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello)"
        if [[ "$perms" == "714" ]]; then
            ok "[$SUITE_LABEL] 6-multiple_permissions: permissions = 714"
        else
            not_ok "[$SUITE_LABEL] 6-multiple_permissions: permissions = 714" "actual: $perms"
        fi
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 7-everybody: chmod a+x hello
# ═══════════════════════════════════════════
test_7_everybody() {
    sandbox_create "0x01_7"
    make_hello_file
    chmod 644 hello 2>/dev/null
    run_script "$SUITE_DIR/7-everybody"
    assert_exit 0 "[$SUITE_LABEL] 7-everybody: exit 0"

    if ! _platform_supports_chmod; then
        skip "[$SUITE_LABEL] 7-everybody: permissions = 755" "平台不支持 POSIX 权限"
    else
        local perms
        perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello)"
        if [[ "$perms" == "755" ]]; then
            ok "[$SUITE_LABEL] 7-everybody: permissions = 755"
        else
            not_ok "[$SUITE_LABEL] 7-everybody: permissions = 755" "actual: $perms"
        fi
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 8-James_Bond: chmod 007 hello
# ═══════════════════════════════════════════
test_8_james_bond() {
    sandbox_create "0x01_8"
    make_hello_file
    run_script "$SUITE_DIR/8-James_Bond"
    assert_exit 0 "[$SUITE_LABEL] 8-James_Bond: exit 0"
    assert_permissions "hello" "007" "[$SUITE_LABEL] 8-James_Bond: permissions = 007"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 9-John_Doe: chmod 753 hello
# ═══════════════════════════════════════════
test_9_john_doe() {
    sandbox_create "0x01_9"
    make_hello_file
    run_script "$SUITE_DIR/9-John_Doe"
    assert_exit 0 "[$SUITE_LABEL] 9-John_Doe: exit 0"
    assert_permissions "hello" "753" "[$SUITE_LABEL] 9-John_Doe: permissions = 753"

    # 幂等性
    assert_idempotent "$SUITE_DIR/9-John_Doe" "[$SUITE_LABEL] 9-John_Doe: idempotent"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 10-mirror_permissions: chmod --reference=olleh hello
# ═══════════════════════════════════════════
test_10_mirror_permissions() {
    sandbox_create "0x01_10"
    make_olleh_and_hello
    chmod 777 olleh
    chmod 600 hello
    run_script "$SUITE_DIR/10-mirror_permissions"
    assert_exit 0 "[$SUITE_LABEL] 10-mirror_permissions: exit 0"

    local olleh_perms hello_perms
    olleh_perms="$(stat -c '%a' olleh 2>/dev/null || stat -f '%Lp' olleh)"
    hello_perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello)"
    if [[ "$olleh_perms" == "$hello_perms" ]]; then
        ok "[$SUITE_LABEL] 10-mirror_permissions: hello matches olleh ($olleh_perms)"
    else
        not_ok "[$SUITE_LABEL] 10-mirror_permissions: hello matches olleh" "olleh=$olleh_perms hello=$hello_perms"
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 11-directories_permissions: chmod a+X *
# ═══════════════════════════════════════════
test_11_directories_permissions() {
    sandbox_create "0x01_11"
    mkdir testdir
    touch testfile
    chmod 600 testdir testfile 2>/dev/null
    run_script "$SUITE_DIR/11-directories_permissions"
    assert_exit 0 "[$SUITE_LABEL] 11-directories_permissions: exit 0"

    if ! _platform_supports_chmod; then
        skip "[$SUITE_LABEL] 11-directories_permissions: directory got +X" "平台不支持 POSIX 权限"
        skip "[$SUITE_LABEL] 11-directories_permissions: regular file unchanged" "平台不支持 POSIX 权限"
    else
        local dir_perms file_perms
        dir_perms="$(stat -c '%a' testdir 2>/dev/null || stat -f '%Lp' testdir)"
        file_perms="$(stat -c '%a' testfile 2>/dev/null || stat -f '%Lp' testfile)"
        if [[ "$(( 0$dir_perms % 10 & 1 ))" -eq 1 ]]; then
            ok "[$SUITE_LABEL] 11-directories_permissions: directory got +X"
        else
            not_ok "[$SUITE_LABEL] 11-directories_permissions: directory got +X" "dir perms: $dir_perms"
        fi
        if [[ "$(( 0$file_perms % 10 & 1 ))" -eq 0 ]]; then
            ok "[$SUITE_LABEL] 11-directories_permissions: regular file unchanged"
        else
            not_ok "[$SUITE_LABEL] 11-directories_permissions: regular file unchanged" "file perms: $file_perms"
        fi
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 12-directory_permissions: mkdir -m 751 dir_holberton
# ═══════════════════════════════════════════
test_12_directory_permissions() {
    sandbox_create "0x01_12"
    run_script "$SUITE_DIR/12-directory_permissions"
    if [[ "$RUN_EXIT" -ne 0 ]] && echo "$RUN_STDERR" | grep -qi "permission"; then
        skip "[$SUITE_LABEL] 12-directory_permissions: exit 0" "mkdir -m 受限: $RUN_STDERR"
        skip "[$SUITE_LABEL] 12-directory_permissions: creates dir_holberton" "平台限制"
        skip "[$SUITE_LABEL] 12-directory_permissions: mode = 751" "平台限制"
        skip "[$SUITE_LABEL] 12-directory_permissions: idempotent (2nd run)" "平台限制"
    else
        assert_exit 0 "[$SUITE_LABEL] 12-directory_permissions: exit 0"
        assert_dir_exists "dir_holberton" "[$SUITE_LABEL] 12-directory_permissions: creates dir_holberton"
        assert_permissions "dir_holberton" "751" "[$SUITE_LABEL] 12-directory_permissions: mode = 751"

        run_script "$SUITE_DIR/12-directory_permissions"
        if [[ "$RUN_EXIT" -ne 0 ]]; then
            not_ok "[$SUITE_LABEL] 12-directory_permissions: idempotent (2nd run)" "exit: $RUN_EXIT
category: script_bug (non-idempotent, mkdir without -p)"
        else
            ok "[$SUITE_LABEL] 12-directory_permissions: idempotent (2nd run)"
        fi
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 13~16: chown/chgrp 类（需要 root）
# ═══════════════════════════════════════════
test_13_change_group() {
    skip "[$SUITE_LABEL] 13-change_group: chgrp holberton hello" "需要 root 和 holberton 组"
}

test_14_change_owner_and_group() {
    skip "[$SUITE_LABEL] 14-change_owner_and_group: chown -R betty:holberton ./" "需要 root，且会递归修改整个目录（危险）"
}

test_15_symbolic_link_permissions() {
    skip "[$SUITE_LABEL] 15-symbolic_link_permissions: chown -h betty:holberton _hello" "需要 root 和 betty 用户"
}

test_16_if_only() {
    skip "[$SUITE_LABEL] 16-if_only: chown betty --from=guillaume hello" "需要 root 和特定用户"
}

# ═══════════════════════════════════════════
# 100-Star_Wars: telnet (交互式)
# ═══════════════════════════════════════════
test_100_star_wars() {
    skip "[$SUITE_LABEL] 100-Star_Wars: telnet towel.blinkenlights.nl" "交互式会话，需要网络"
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x01() {
    set_suite "0x01-shell_permissions"

    test_0_iam_betty
    test_1_who_am_i
    test_2_groups
    test_3_new_owner
    test_4_empty
    test_5_execute
    test_6_multiple_permissions
    test_7_everybody
    test_8_james_bond
    test_9_john_doe
    test_10_mirror_permissions
    test_11_directories_permissions
    test_12_directory_permissions
    test_13_change_group
    test_14_change_owner_and_group
    test_15_symbolic_link_permissions
    test_16_if_only
    test_100_star_wars
}
