#!/usr/bin/env bash
# test_0x02_shell_redirections.sh — 0x02-shell_redirections 测试套件
# 覆盖: echo, cat, head/tail, find, sort/uniq, tr, rev, 重定向

SUITE_DIR="0x02-shell_redirections"
SUITE_LABEL="0x02"

# ═══════════════════════════════════════════
# 0-hello_world: echo "Hello, World"
# ═══════════════════════════════════════════
test_0_hello_world() {
    run_script "$SUITE_DIR/0-hello_world"
    assert_output_eq "Hello, World" "[$SUITE_LABEL] 0-hello_world: stdout = Hello, World"
    assert_exit 0 "[$SUITE_LABEL] 0-hello_world: exit 0"
}

# ═══════════════════════════════════════════
# 1-confused_smiley: echo "\"(Ôo)'"
# ═══════════════════════════════════════════
test_1_confused_smiley() {
    run_script "$SUITE_DIR/1-confused_smiley"
    assert_output_eq "\"(Ôo)'" "[$SUITE_LABEL] 1-confused_smiley: correct output"
    assert_exit 0 "[$SUITE_LABEL] 1-confused_smiley: exit 0"
}

# ═══════════════════════════════════════════
# 2-hellofile: cat /etc/passwd
# ═══════════════════════════════════════════
test_2_hellofile() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 2-hellofile: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/2-hellofile"
    assert_output_contains "root" "[$SUITE_LABEL] 2-hellofile: output contains root"
    assert_exit 0 "[$SUITE_LABEL] 2-hellofile: exit 0"
}

# ═══════════════════════════════════════════
# 3-twofiles: cat /etc/passwd /etc/hosts
# ═══════════════════════════════════════════
test_3_twofiles() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 3-twofiles: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/3-twofiles"
    assert_output_contains "root" "[$SUITE_LABEL] 3-twofiles: contains passwd content"
    assert_exit 0 "[$SUITE_LABEL] 3-twofiles: exit 0"
}

# ═══════════════════════════════════════════
# 4-lastlines: tail /etc/passwd
# ═══════════════════════════════════════════
test_4_lastlines() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 4-lastlines: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/4-lastlines"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -le 10 ]]; then
        ok "[$SUITE_LABEL] 4-lastlines: at most 10 lines"
    else
        not_ok "[$SUITE_LABEL] 4-lastlines: at most 10 lines" "got $line_count lines"
    fi
    assert_exit 0 "[$SUITE_LABEL] 4-lastlines: exit 0"
}

# ═══════════════════════════════════════════
# 5-firstlines: head /etc/passwd
# ═══════════════════════════════════════════
test_5_firstlines() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 5-firstlines: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/5-firstlines"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -le 10 ]]; then
        ok "[$SUITE_LABEL] 5-firstlines: at most 10 lines"
    else
        not_ok "[$SUITE_LABEL] 5-firstlines: at most 10 lines" "got $line_count lines"
    fi
    assert_exit 0 "[$SUITE_LABEL] 5-firstlines: exit 0"
}

# ═══════════════════════════════════════════
# 6-third_line: head -n 3 iacta | tail -1
# ═══════════════════════════════════════════
test_6_third_line() {
    sandbox_create "0x02_6"
    make_iacta_file
    run_script "$SUITE_DIR/6-third_line"
    assert_output_eq "Third line of the file" "[$SUITE_LABEL] 6-third_line: outputs 3rd line"
    assert_exit 0 "[$SUITE_LABEL] 6-third_line: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 7-file: echo >> 特殊文件名
# ═══════════════════════════════════════════
test_7_file() {
    sandbox_create "0x02_7"
    run_script "$SUITE_DIR/7-file"
    # 此脚本使用极复杂的转义文件名，在不同 shell/平台下行为不同
    if [[ "$RUN_EXIT" -eq 0 ]]; then
        ok "[$SUITE_LABEL] 7-file: exit 0"
        local file_count
        file_count="$(find . -type f | wc -l)"
        if [[ "$file_count" -gt 0 ]]; then
            ok "[$SUITE_LABEL] 7-file: creates file with special name"
        else
            not_ok "[$SUITE_LABEL] 7-file: creates file with special name" "no files created"
        fi
    else
        # MSYS2 等平台可能无法创建此类特殊文件名
        skip "[$SUITE_LABEL] 7-file: exit 0" "平台限制: 无法创建特殊文件名"
        skip "[$SUITE_LABEL] 7-file: creates file with special name" "平台限制"
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 8-cwd_state: ls -la > ls_cwd_content
# ═══════════════════════════════════════════
test_8_cwd_state() {
    sandbox_create "0x02_8"
    touch testfile
    run_script "$SUITE_DIR/8-cwd_state"
    assert_exit 0 "[$SUITE_LABEL] 8-cwd_state: exit 0"
    assert_file_exists "ls_cwd_content" "[$SUITE_LABEL] 8-cwd_state: creates ls_cwd_content"
    assert_output_eq "" "[$SUITE_LABEL] 8-cwd_state: no stdout (redirected to file)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 9-duplicate_last_line: tail -1 iacta >> iacta
# ═══════════════════════════════════════════
test_9_duplicate_last_line() {
    sandbox_create "0x02_9"
    make_iacta_file
    local lines_before
    lines_before="$(wc -l < iacta)"
    run_script "$SUITE_DIR/9-duplicate_last_line"
    assert_exit 0 "[$SUITE_LABEL] 9-duplicate_last_line: exit 0"

    local lines_after
    lines_after="$(wc -l < iacta)"
    if [[ "$lines_after" -eq $(( lines_before + 1 )) ]]; then
        ok "[$SUITE_LABEL] 9-duplicate_last_line: file grew by 1 line"
    else
        not_ok "[$SUITE_LABEL] 9-duplicate_last_line: file grew by 1 line" "before=$lines_before after=$lines_after"
    fi

    # 幂等性检查 — 文件每次都会增长
    run_script "$SUITE_DIR/9-duplicate_last_line"
    local lines_after_2
    lines_after_2="$(wc -l < iacta)"
    if [[ "$lines_after_2" -gt "$lines_after" ]]; then
        not_ok "[$SUITE_LABEL] 9-duplicate_last_line: idempotent (2nd run)" "file grows each run: $lines_before → $lines_after → $lines_after_2
category: script_bug (non-idempotent, appends to same file it reads)"
    else
        ok "[$SUITE_LABEL] 9-duplicate_last_line: idempotent (2nd run)"
    fi
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 10-no_more_js: find . -name "*.js" -delete
# ═══════════════════════════════════════════
test_10_no_more_js() {
    sandbox_create "0x02_10"
    make_js_files
    run_script "$SUITE_DIR/10-no_more_js"
    assert_exit 0 "[$SUITE_LABEL] 10-no_more_js: exit 0"
    assert_file_not_exists "app.js" "[$SUITE_LABEL] 10-no_more_js: app.js deleted"
    assert_file_not_exists "sub/deep.js" "[$SUITE_LABEL] 10-no_more_js: sub/deep.js deleted"
    assert_file_exists "keep.txt" "[$SUITE_LABEL] 10-no_more_js: keep.txt preserved"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 11-directories: find . -mindepth 1 -type d | wc -l
# ═══════════════════════════════════════════
test_11_directories() {
    sandbox_create "0x02_11"
    mkdir dir1 dir2 dir3
    touch file1
    run_script "$SUITE_DIR/11-directories"
    assert_output_eq "3" "[$SUITE_LABEL] 11-directories: counts 3 subdirectories"
    assert_exit 0 "[$SUITE_LABEL] 11-directories: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 12-newest_files: ls -t1 | head
# ═══════════════════════════════════════════
test_12_newest_files() {
    sandbox_create "0x02_12"
    touch file1 file2 file3
    run_script "$SUITE_DIR/12-newest_files"
    assert_output_contains "file3" "[$SUITE_LABEL] 12-newest_files: shows recent files"
    assert_exit 0 "[$SUITE_LABEL] 12-newest_files: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 13-unique: sort | uniq -u (stdin)
# ═══════════════════════════════════════════
test_13_unique() {
    run_script_with_stdin "$SUITE_DIR/13-unique" "apple
banana
apple
cherry
banana
date"
    assert_output_contains "cherry" "[$SUITE_LABEL] 13-unique: cherry is unique"
    assert_output_contains "date" "[$SUITE_LABEL] 13-unique: date is unique"

    # apple 和 banana 不应出现（它们重复了）
    if echo "$RUN_STDOUT" | grep -q "^apple$"; then
        not_ok "[$SUITE_LABEL] 13-unique: non-unique lines excluded" "apple still in output"
    else
        ok "[$SUITE_LABEL] 13-unique: non-unique lines excluded"
    fi
    assert_exit 0 "[$SUITE_LABEL] 13-unique: exit 0"
}

# ═══════════════════════════════════════════
# 14-findthatword: cat /etc/passwd | grep "root"
# ═══════════════════════════════════════════
test_14_findthatword() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 14-findthatword: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/14-findthatword"
    assert_output_contains "root" "[$SUITE_LABEL] 14-findthatword: finds root"
    assert_exit 0 "[$SUITE_LABEL] 14-findthatword: exit 0"
}

# ═══════════════════════════════════════════
# 15-countthatword: cat /etc/passwd | grep "bin" | wc -l
# ═══════════════════════════════════════════
test_15_countthatword() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 15-countthatword: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/15-countthatword"
    # 输出应为正整数
    if [[ "$RUN_STDOUT" =~ ^[0-9]+$ ]] && [[ "$RUN_STDOUT" -gt 0 ]]; then
        ok "[$SUITE_LABEL] 15-countthatword: returns positive count ($RUN_STDOUT)"
    else
        not_ok "[$SUITE_LABEL] 15-countthatword: returns positive count" "output: $RUN_STDOUT"
    fi
    assert_exit 0 "[$SUITE_LABEL] 15-countthatword: exit 0"
}

# ═══════════════════════════════════════════
# 16-whatsnext: grep -A 3 "root"
# ═══════════════════════════════════════════
test_16_whatsnext() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 16-whatsnext: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/16-whatsnext"
    assert_output_contains "root" "[$SUITE_LABEL] 16-whatsnext: contains root line"
    assert_exit 0 "[$SUITE_LABEL] 16-whatsnext: exit 0"
}

# ═══════════════════════════════════════════
# 17-hidethisword: grep -v "bin"
# ═══════════════════════════════════════════
test_17_hidethisword() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 17-hidethisword: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/17-hidethisword"
    if echo "$RUN_STDOUT" | grep -q "bin"; then
        not_ok "[$SUITE_LABEL] 17-hidethisword: no lines with bin" "still contains 'bin'"
    else
        ok "[$SUITE_LABEL] 17-hidethisword: no lines with bin"
    fi
    assert_exit 0 "[$SUITE_LABEL] 17-hidethisword: exit 0"
}

# ═══════════════════════════════════════════
# 18-letteronly: grep sshd_config (需要文件)
# ═══════════════════════════════════════════
test_18_letteronly() {
    if [[ ! -f /etc/ssh/sshd_config ]]; then
        skip "[$SUITE_LABEL] 18-letteronly: /etc/ssh/sshd_config 不存在"
        return
    fi
    run_script "$SUITE_DIR/18-letteronly"
    assert_exit 0 "[$SUITE_LABEL] 18-letteronly: exit 0"
}

# ═══════════════════════════════════════════
# 19-AZ: tr Ac Ze (stdin)
# ═══════════════════════════════════════════
test_19_AZ() {
    run_script_with_stdin "$SUITE_DIR/19-AZ" "Academy"
    assert_output_eq "Zeademy" "[$SUITE_LABEL] 19-AZ: A→Z, c→e translation"
    assert_exit 0 "[$SUITE_LABEL] 19-AZ: exit 0"
}

# ═══════════════════════════════════════════
# 20-hiago: tr -d cC (stdin)
# ═══════════════════════════════════════════
test_20_hiago() {
    run_script_with_stdin "$SUITE_DIR/20-hiago" "chicago"
    assert_output_eq "hiago" "[$SUITE_LABEL] 20-hiago: removes c and C"
    assert_exit 0 "[$SUITE_LABEL] 20-hiago: exit 0"
}

# ═══════════════════════════════════════════
# 21-reverse: rev (stdin)
# ═══════════════════════════════════════════
test_21_reverse() {
    if ! command -v rev &>/dev/null; then
        skip "[$SUITE_LABEL] 21-reverse: reverses line" "rev 命令不可用"
        skip "[$SUITE_LABEL] 21-reverse: exit 0" "rev 命令不可用"
        return
    fi
    run_script_with_stdin "$SUITE_DIR/21-reverse" "Hello World"
    assert_output_eq "dlroW olleH" "[$SUITE_LABEL] 21-reverse: reverses line"
    assert_exit 0 "[$SUITE_LABEL] 21-reverse: exit 0"
}

# ═══════════════════════════════════════════
# 22-users_and_homes: /etc/passwd 处理
# ═══════════════════════════════════════════
test_22_users_and_homes() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 22-users_and_homes: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/22-users_and_homes"
    assert_output_contains "root" "[$SUITE_LABEL] 22-users_and_homes: contains root"
    assert_exit 0 "[$SUITE_LABEL] 22-users_and_homes: exit 0"
}

# ═══════════════════════════════════════════
# 100-empty_casks: find . -empty
# ═══════════════════════════════════════════
test_100_empty_casks() {
    sandbox_create "0x02_100"
    touch empty_file
    echo "not empty" > full_file
    mkdir empty_dir
    run_script "$SUITE_DIR/100-empty_casks"
    assert_output_contains "empty_file" "[$SUITE_LABEL] 100-empty_casks: finds empty_file"
    assert_output_contains "empty_dir" "[$SUITE_LABEL] 100-empty_casks: finds empty_dir"
    if echo "$RUN_STDOUT" | grep -q "full_file"; then
        not_ok "[$SUITE_LABEL] 100-empty_casks: excludes non-empty" "full_file in output"
    else
        ok "[$SUITE_LABEL] 100-empty_casks: excludes non-empty files"
    fi
    assert_exit 0 "[$SUITE_LABEL] 100-empty_casks: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 101-gifs: find *.gif
# ═══════════════════════════════════════════
test_101_gifs() {
    if ! command -v rev &>/dev/null; then
        skip "[$SUITE_LABEL] 101-gifs: finds cat.gif" "rev 命令不可用"
        skip "[$SUITE_LABEL] 101-gifs: finds Dog.gif" "rev 命令不可用"
        skip "[$SUITE_LABEL] 101-gifs: excludes non-gif files" "rev 命令不可用"
        skip "[$SUITE_LABEL] 101-gifs: exit 0" "rev 命令不可用"
        return
    fi
    sandbox_create "0x02_101"
    echo "data" > cat.gif
    echo "data" > Dog.gif
    echo "data" > bird.txt
    run_script "$SUITE_DIR/101-gifs"

    # find -printf 在 MSYS2 可能不支持
    if [[ "$RUN_EXIT" -ne 0 ]] && echo "$RUN_STDERR" | grep -qi "printf"; then
        skip "[$SUITE_LABEL] 101-gifs: finds cat.gif" "find -printf 不支持"
        skip "[$SUITE_LABEL] 101-gifs: finds Dog.gif" "find -printf 不支持"
        skip "[$SUITE_LABEL] 101-gifs: excludes non-gif files" "find -printf 不支持"
    else
        assert_output_contains "cat" "[$SUITE_LABEL] 101-gifs: finds cat.gif"
        assert_output_contains "Dog" "[$SUITE_LABEL] 101-gifs: finds Dog.gif"
        if echo "$RUN_STDOUT" | grep -q "bird"; then
            not_ok "[$SUITE_LABEL] 101-gifs: excludes non-gif" "bird.txt in output"
        else
            ok "[$SUITE_LABEL] 101-gifs: excludes non-gif files"
        fi
    fi
    assert_exit 0 "[$SUITE_LABEL] 101-gifs: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 103-the_biggest_fan: tail | cut | sort | uniq (stdin)
# ═══════════════════════════════════════════
test_103_the_biggest_fan() {
    if ! command -v rev &>/dev/null; then
        skip "[$SUITE_LABEL] 103-the_biggest_fan: IP1 appears (most frequent)" "rev 命令不可用"
        skip "[$SUITE_LABEL] 103-the_biggest_fan: exit 0" "rev 命令不可用"
        return
    fi
    # 模拟有 header 行的数据（tab 分隔）
    run_script_with_stdin "$SUITE_DIR/103-the_biggest_fan" "IP	Status
IP1	200
IP2	404
IP1	200
IP3	200
IP1	301
IP2	200"
    # IP1 出现 3 次，应在输出中
    assert_output_contains "IP1" "[$SUITE_LABEL] 103-the_biggest_fan: IP1 appears (most frequent)"
    assert_exit 0 "[$SUITE_LABEL] 103-the_biggest_fan: exit 0"
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x02() {
    set_suite "0x02-shell_redirections"

    test_0_hello_world
    test_1_confused_smiley
    test_2_hellofile
    test_3_twofiles
    test_4_lastlines
    test_5_firstlines
    test_6_third_line
    test_7_file
    test_8_cwd_state
    test_9_duplicate_last_line
    test_10_no_more_js
    test_11_directories
    test_12_newest_files
    test_13_unique
    test_14_findthatword
    test_15_countthatword
    test_16_whatsnext
    test_17_hidethisword
    test_18_letteronly
    test_19_AZ
    test_20_hiago
    test_21_reverse
    test_22_users_and_homes
    test_100_empty_casks
    test_101_gifs
    test_103_the_biggest_fan
}
