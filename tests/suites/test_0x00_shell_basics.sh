#!/usr/bin/env bash
# test_0x00_shell_basics.sh — 0x00-shell_basics 测试套件
# 覆盖: 目录操作、文件操作、符号链接、emacs清理、树创建
# 断言数: ~32

SUITE_DIR="0x00-shell_basics"
SUITE_LABEL="0x00"

# ═══════════════════════════════════════════
# 0-current_working_directory: pwd
# ═══════════════════════════════════════════
test_0_cwd() {
    sandbox_create "0x00_0"
    run_script "$SUITE_DIR/0-current_working_directory"
    assert_output_eq "$(pwd)" "[$SUITE_LABEL] 0-current_working_directory: stdout = pwd"
    assert_exit 0 "[$SUITE_LABEL] 0-current_working_directory: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 1-listit: ls
# ═══════════════════════════════════════════
test_1_listit() {
    sandbox_create "0x00_1"
    # 在沙箱中放一些文件，以便 ls 有输出
    touch file_a file_b
    local expected
    expected="$(ls)"
    run_script "$SUITE_DIR/1-listit"
    assert_output_eq "$expected" "[$SUITE_LABEL] 1-listit: stdout = ls output"
    assert_exit 0 "[$SUITE_LABEL] 1-listit: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 2-bring_me_home: cd (subshell only)
# ═══════════════════════════════════════════
test_2_bring_me_home() {
    sandbox_create "0x00_2"
    run_script "$SUITE_DIR/2-bring_me_home"
    # cd 在 subshell 中执行，不影响父进程
    # 仅验证 exit 0
    assert_exit 0 "[$SUITE_LABEL] 2-bring_me_home: exit 0 (cd in subshell)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 3-listfiles: ls -l
# ═══════════════════════════════════════════
test_3_listfiles() {
    sandbox_create "0x00_3"
    touch testfile
    run_script "$SUITE_DIR/3-listfiles"
    assert_output_contains "testfile" "[$SUITE_LABEL] 3-listfiles: output contains staged file"
    assert_exit 0 "[$SUITE_LABEL] 3-listfiles: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 4-listmorefiles: ls -al
# ═══════════════════════════════════════════
test_4_listmorefiles() {
    sandbox_create "0x00_4"
    touch visible
    touch .hidden
    run_script "$SUITE_DIR/4-listmorefiles"
    assert_output_contains ".hidden" "[$SUITE_LABEL] 4-listmorefiles: shows hidden files"
    assert_exit 0 "[$SUITE_LABEL] 4-listmorefiles: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 5-listfilesdigitonly: ls -anl
# ═══════════════════════════════════════════
test_5_listfilesdigitonly() {
    sandbox_create "0x00_5"
    touch digit_test
    run_script "$SUITE_DIR/5-listfilesdigitonly"
    # 应包含数字 UID/GID（至少一个数字序列）
    assert_output_matches "[0-9]+" "[$SUITE_LABEL] 5-listfilesdigitonly: shows numeric UIDs"
    assert_exit 0 "[$SUITE_LABEL] 5-listfilesdigitonly: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 6-firstdirectory: mkdir /tmp/holberton
# ═══════════════════════════════════════════
test_6_firstdirectory() {
    # 清理前置条件
    rm -rf /tmp/holberton 2>/dev/null
    run_script "$SUITE_DIR/6-firstdirectory"
    assert_exit 0 "[$SUITE_LABEL] 6-firstdirectory: exit 0 (first run)"
    assert_dir_exists "/tmp/holberton" "[$SUITE_LABEL] 6-firstdirectory: creates /tmp/holberton"

    # 幂等性检查 — 预期二次失败（mkdir 无 -p）
    run_script "$SUITE_DIR/6-firstdirectory"
    if [[ "$RUN_EXIT" -ne 0 ]]; then
        not_ok "[$SUITE_LABEL] 6-firstdirectory: idempotent (2nd run)" "exit: $RUN_EXIT
expected: exit 0 (script should use mkdir -p)
category: script_bug (non-idempotent, mkdir without -p)"
    else
        ok "[$SUITE_LABEL] 6-firstdirectory: idempotent (2nd run)"
    fi

    # 清理
    rm -rf /tmp/holberton 2>/dev/null
}

# ═══════════════════════════════════════════
# 7-movethatfile: mv /tmp/betty /tmp/holberton
# ═══════════════════════════════════════════
test_7_movethatfile() {
    # 前置条件：创建源文件和目标目录
    mkdir -p /tmp/holberton
    touch /tmp/betty
    run_script "$SUITE_DIR/7-movethatfile"
    assert_exit 0 "[$SUITE_LABEL] 7-movethatfile: exit 0"
    assert_file_exists "/tmp/holberton/betty" "[$SUITE_LABEL] 7-movethatfile: file moved to /tmp/holberton/"
    assert_file_not_exists "/tmp/betty" "[$SUITE_LABEL] 7-movethatfile: source file removed"

    # 幂等性 — 预期二次失败（源文件已不存在）
    run_script "$SUITE_DIR/7-movethatfile"
    if [[ "$RUN_EXIT" -ne 0 ]]; then
        not_ok "[$SUITE_LABEL] 7-movethatfile: idempotent (2nd run)" "exit: $RUN_EXIT
expected: exit 0
category: script_bug (non-idempotent, source file consumed by first run)"
    else
        ok "[$SUITE_LABEL] 7-movethatfile: idempotent (2nd run)"
    fi

    rm -rf /tmp/holberton /tmp/betty 2>/dev/null
}

# ═══════════════════════════════════════════
# 8-firstdelete: rm /tmp/holberton/betty
# ═══════════════════════════════════════════
test_8_firstdelete() {
    mkdir -p /tmp/holberton
    touch /tmp/holberton/betty
    run_script "$SUITE_DIR/8-firstdelete"
    assert_exit 0 "[$SUITE_LABEL] 8-firstdelete: exit 0"
    assert_file_not_exists "/tmp/holberton/betty" "[$SUITE_LABEL] 8-firstdelete: file deleted"

    # 幂等性 — 预期二次失败
    run_script "$SUITE_DIR/8-firstdelete"
    if [[ "$RUN_EXIT" -ne 0 ]]; then
        not_ok "[$SUITE_LABEL] 8-firstdelete: idempotent (2nd run)" "exit: $RUN_EXIT
expected: exit 0
category: script_bug (non-idempotent, file already deleted)"
    else
        ok "[$SUITE_LABEL] 8-firstdelete: idempotent (2nd run)"
    fi

    rm -rf /tmp/holberton 2>/dev/null
}

# ═══════════════════════════════════════════
# 9-firstdirdeletion: rmdir /tmp/holberton
# ═══════════════════════════════════════════
test_9_firstdirdeletion() {
    mkdir -p /tmp/holberton
    run_script "$SUITE_DIR/9-firstdirdeletion"
    assert_exit 0 "[$SUITE_LABEL] 9-firstdirdeletion: exit 0"
    if [[ ! -d /tmp/holberton ]]; then
        ok "[$SUITE_LABEL] 9-firstdirdeletion: directory removed"
    else
        not_ok "[$SUITE_LABEL] 9-firstdirdeletion: directory removed" "directory still exists"
    fi

    # 幂等性 — 预期二次失败
    run_script "$SUITE_DIR/9-firstdirdeletion"
    if [[ "$RUN_EXIT" -ne 0 ]]; then
        not_ok "[$SUITE_LABEL] 9-firstdirdeletion: idempotent (2nd run)" "exit: $RUN_EXIT
category: script_bug (non-idempotent, directory already removed)"
    else
        ok "[$SUITE_LABEL] 9-firstdirdeletion: idempotent (2nd run)"
    fi
}

# ═══════════════════════════════════════════
# 10-back: cd -
# ═══════════════════════════════════════════
test_10_back() {
    sandbox_create "0x00_10"
    run_script "$SUITE_DIR/10-back"
    # cd - 在 subshell 中仅打印上一个目录
    assert_exit 0 "[$SUITE_LABEL] 10-back: exit 0 (cd - in subshell)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 11-lists: ls -al . .. /boot
# ═══════════════════════════════════════════
test_11_lists() {
    sandbox_create "0x00_11"
    run_script "$SUITE_DIR/11-lists"
    # /boot 可能不存在
    if [[ -d /boot ]]; then
        assert_exit 0 "[$SUITE_LABEL] 11-lists: exit 0"
    else
        # /boot 不存在会导致非零退出
        skip "[$SUITE_LABEL] 11-lists: exit 0" "/boot 目录不存在"
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 12-file_type: file /tmp/iamafile
# ═══════════════════════════════════════════
test_12_file_type() {
    # 前置条件
    touch /tmp/iamafile
    run_script "$SUITE_DIR/12-file_type"
    assert_exit 0 "[$SUITE_LABEL] 12-file_type: exit 0"
    assert_output_contains "iamafile" "[$SUITE_LABEL] 12-file_type: output contains filename"
    rm -f /tmp/iamafile
}

# ═══════════════════════════════════════════
# 13-symbolic_link: ln -s /bin/ls __ls__
# ═══════════════════════════════════════════
test_13_symbolic_link() {
    sandbox_create "0x00_13"
    run_script "$SUITE_DIR/13-symbolic_link"
    assert_exit 0 "[$SUITE_LABEL] 13-symbolic_link: exit 0"

    # 符号链接检查（平台兼容：MSYS2 对普通文件创建副本而非符号链接）
    if _platform_supports_symlinks; then
        assert_symlink "./__ls__" "/bin/ls" "[$SUITE_LABEL] 13-symbolic_link: __ls__ → /bin/ls"

        # 幂等性 — 预期二次失败
        run_script "$SUITE_DIR/13-symbolic_link"
        if [[ "$RUN_EXIT" -ne 0 ]]; then
            not_ok "[$SUITE_LABEL] 13-symbolic_link: idempotent (2nd run)" "exit: $RUN_EXIT
expected: exit 0 (script should use ln -sf)
category: script_bug (non-idempotent, ln -s without -f)"
        else
            ok "[$SUITE_LABEL] 13-symbolic_link: idempotent (2nd run)"
        fi
    else
        skip "[$SUITE_LABEL] 13-symbolic_link: __ls__ → /bin/ls" "MSYS2 不支持普通文件符号链接"
        skip "[$SUITE_LABEL] 13-symbolic_link: idempotent (2nd run)" "MSYS2 不支持普通文件符号链接"
    fi

    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 14-copy_html: cp -u *.html ..
# ═══════════════════════════════════════════
test_14_copy_html() {
    sandbox_create "0x00_14"
    # 创建子目录结构：sandbox/child/ 放 HTML，sandbox/ 作为 ..
    mkdir -p child
    touch child/index.html child/about.html child/not_html.txt
    # 临时将沙箱指向 child/ 使脚本从 child/ 运行
    _SANDBOX_DIR="$(pwd)/child"
    run_script "$SUITE_DIR/14-copy_html"
    assert_exit 0 "[$SUITE_LABEL] 14-copy_html: exit 0"

    # 验证：HTML 应出现在沙箱根目录（child/ 的 ..）
    if [[ -f "index.html" ]] || [[ -f "about.html" ]]; then
        ok "[$SUITE_LABEL] 14-copy_html: HTML files copied to parent"
    else
        not_ok "[$SUITE_LABEL] 14-copy_html: HTML files copied to parent" "no HTML files found in parent dir"
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 15-lets_move: mv [[:upper:]]* /tmp/u/
# ═══════════════════════════════════════════
test_15_lets_move() {
    sandbox_create "0x00_15"
    mkdir -p /tmp/u
    make_uppercase_files
    run_script "$SUITE_DIR/15-lets_move"
    assert_exit 0 "[$SUITE_LABEL] 15-lets_move: exit 0"

    # 大写开头的文件应被移走
    if [[ ! -f "Hello" ]] && [[ ! -f "World" ]]; then
        ok "[$SUITE_LABEL] 15-lets_move: uppercase files moved"
    else
        not_ok "[$SUITE_LABEL] 15-lets_move: uppercase files moved" "uppercase files still in sandbox"
    fi
    assert_file_exists "lowercase" "[$SUITE_LABEL] 15-lets_move: lowercase file kept"

    rm -rf /tmp/u 2>/dev/null
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 16-clean_emacs: rm *~
# ═══════════════════════════════════════════
test_16_clean_emacs() {
    sandbox_create "0x00_16"
    make_emacs_backups
    run_script "$SUITE_DIR/16-clean_emacs"
    assert_exit 0 "[$SUITE_LABEL] 16-clean_emacs: exit 0"
    assert_file_not_exists "file1.txt~" "[$SUITE_LABEL] 16-clean_emacs: backup file1.txt~ removed"
    assert_file_not_exists "file2.sh~" "[$SUITE_LABEL] 16-clean_emacs: backup file2.sh~ removed"
    assert_file_exists "normal.txt" "[$SUITE_LABEL] 16-clean_emacs: normal.txt kept"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 17-tree: mkdir -p welcome/to/holberton
# ═══════════════════════════════════════════
test_17_tree() {
    sandbox_create "0x00_17"
    run_script "$SUITE_DIR/17-tree"
    assert_exit 0 "[$SUITE_LABEL] 17-tree: exit 0"
    assert_dir_exists "welcome/to/holberton" "[$SUITE_LABEL] 17-tree: creates welcome/to/holberton"

    # 幂等性（mkdir -p 是幂等的）
    assert_idempotent "$SUITE_DIR/17-tree" "[$SUITE_LABEL] 17-tree: idempotent (mkdir -p)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 18-commas: ls -ampv
# ═══════════════════════════════════════════
test_18_commas() {
    sandbox_create "0x00_18"
    touch alpha beta gamma
    run_script "$SUITE_DIR/18-commas"
    # ls -m 输出逗号分隔，应包含文件名
    assert_output_contains "alpha" "[$SUITE_LABEL] 18-commas: output contains staged files"
    assert_exit 0 "[$SUITE_LABEL] 18-commas: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x00() {
    set_suite "0x00-shell_basics"

    test_0_cwd
    test_1_listit
    test_2_bring_me_home
    test_3_listfiles
    test_4_listmorefiles
    test_5_listfilesdigitonly
    test_6_firstdirectory
    test_7_movethatfile
    test_8_firstdelete
    test_9_firstdirdeletion
    test_10_back
    test_11_lists
    test_12_file_type
    test_13_symbolic_link
    test_14_copy_html
    test_15_lets_move
    test_16_clean_emacs
    test_17_tree
    test_18_commas
}
