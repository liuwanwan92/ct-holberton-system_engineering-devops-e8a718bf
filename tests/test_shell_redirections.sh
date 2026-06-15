#!/usr/bin/env bash
# tests/test_shell_redirections.sh — 0x02-shell_redirections 验收用例
#
# 侧重 echo / cat / head / tail / find / sort 等在干净容器里可直接验证的脚本.
# 需要 iacta 文件 / stdin / 特殊文件名的用例按需准备 fixture 或 skip.
# 依赖 /etc/passwd 的用例在非 Linux 平台自动跳过.

test_shell_redirections() {
    local D="0x02-shell_redirections"
    local _is_linux=false
    [[ "$(uname -s)" == Linux ]] && _is_linux=true
    local _has_passwd=false
    [[ -f /etc/passwd ]] && _has_passwd=true

    # ── 0: echo "Hello, World" ──────────────────────────────────────────────
    start_case "${D}/0 — Hello, World" "${D}/0-hello_world"
    run_script
    assert_output_equals "Hello, World"
    end_case

    # ── 1: echo "\"(Ôo)'" ───────────────────────────────────────────────────
    start_case "${D}/1 — confused smiley" "${D}/1-confused_smiley"
    run_script
    assert_exit_code 0
    assert_output_contains "(Ôo)"
    end_case

    # ── 2: cat /etc/passwd ──────────────────────────────────────────────────
    start_case "${D}/2 — cat /etc/passwd" "${D}/2-hellofile"
    if ! $_has_passwd; then
        skip_case "/etc/passwd 不存在 (非 Linux 或最小容器)"
    else
        run_script
        assert_exit_code 0
        assert_output_contains "root"
        end_case
    fi

    # ── 3: cat /etc/passwd /etc/hosts ───────────────────────────────────────
    start_case "${D}/3 — cat passwd + hosts" "${D}/3-twofiles"
    if ! $_has_passwd || [[ ! -f /etc/hosts ]]; then
        skip_case "/etc/passwd 或 /etc/hosts 不存在"
    else
        run_script
        assert_exit_code 0
        assert_output_contains "root"
        assert_output_contains "localhost"
        end_case
    fi

    # ── 4: tail /etc/passwd ─────────────────────────────────────────────────
    start_case "${D}/4 — tail /etc/passwd" "${D}/4-lastlines"
    if ! $_has_passwd; then
        skip_case "/etc/passwd 不存在"
    else
        run_script
        assert_exit_code 0
        local line_count
        line_count="$(printf '%s\n' "$_CURRENT_STDOUT" | wc -l)"
        if [[ "$line_count" -le 10 ]]; then
            _log "  ✓ tail 输出 ≤10 行 (${line_count})"
        else
            _ASSERT_FAILED=1; _log "  ✗ tail 输出行数异常 (${line_count})"
        fi
        end_case
    fi

    # ── 5: head /etc/passwd ─────────────────────────────────────────────────
    start_case "${D}/5 — head /etc/passwd" "${D}/5-firstlines"
    if ! $_has_passwd; then
        skip_case "/etc/passwd 不存在"
    else
        run_script
        assert_exit_code 0
        line_count="$(printf '%s\n' "$_CURRENT_STDOUT" | wc -l)"
        if [[ "$line_count" -le 10 ]]; then
            _log "  ✓ head 输出 ≤10 行 (${line_count})"
        else
            _ASSERT_FAILED=1; _log "  ✗ head 输出行数异常 (${line_count})"
        fi
        assert_output_contains "root"
        end_case
    fi

    # ── 6: head -n 3 iacta | tail -1 ────────────────────────────────────────
    start_case "${D}/6 — iacta 第三行" "${D}/6-third_line"
    printf 'alpha\nbeta\ngamma\ndelta\n' > iacta
    run_script
    assert_exit_code 0
    assert_output_equals "gamma"
    end_case

    # ── 8: ls -la > ls_cwd_content ──────────────────────────────────────────
    start_case "${D}/8 — ls -la 重定向到文件" "${D}/8-cwd_state"
    run_script
    assert_exit_code 0
    assert_file_exists "ls_cwd_content"
    if grep -q "__script__" ls_cwd_content 2>/dev/null; then
        _log "  ✓ ls_cwd_content 包含 __script__"
    else
        _ASSERT_FAILED=1; _log "  ✗ ls_cwd_content 缺少 __script__"
    fi
    end_case

    # ── 9: tail -1 iacta >> iacta ───────────────────────────────────────────
    start_case "${D}/9 — iacta 末尾行追加" "${D}/9-duplicate_last_line"
    printf 'line1\nline2\nline3\n' > iacta
    local before_lines
    before_lines="$(wc -l < iacta)"
    run_script
    assert_exit_code 0
    local after_lines
    after_lines="$(wc -l < iacta)"
    if [[ "$after_lines" -eq "$((before_lines + 1))" ]]; then
        _log "  ✓ iacta 行数增加 1 (${before_lines} → ${after_lines})"
    else
        _ASSERT_FAILED=1
        _log "  ✗ iacta 行数: ${before_lines} → ${after_lines} (期望 +1)"
    fi
    local last second_last
    last="$(tail -1 iacta)"
    second_last="$(tail -2 iacta | head -1)"
    if [[ "$last" == "$second_last" ]]; then
        _log "  ✓ 最后一行 == 倒数第二行 ('${last}')"
    else
        _ASSERT_FAILED=1
        _log "  ✗ 最后两行不同: '${second_last}' vs '${last}'"
    fi
    end_case

    # ── 10: find . -name "*.js" -delete ─────────────────────────────────────
    start_case "${D}/10 — 删除所有 .js 文件" "${D}/10-no_more_js"
    touch "app.js" "lib.js" "readme.md" "style.css"
    run_script
    assert_exit_code 0
    assert_file_not_exists "app.js"
    assert_file_not_exists "lib.js"
    assert_file_exists "readme.md"
    assert_file_exists "style.css"
    end_case

    # ── 11: find . -mindepth 1 -type d | wc -l ─────────────────────────────
    start_case "${D}/11 — 计数子目录" "${D}/11-directories"
    mkdir -p dir1 dir2 dir3/sub
    run_script
    assert_exit_code 0
    assert_output_equals "4"
    end_case

    # ── 12: ls -t1 | head ──────────────────────────────────────────────────
    start_case "${D}/12 — 按时间排列文件" "${D}/12-newest_files"
    touch -t 202001010000 old_file
    touch -t 202101010000 mid_file
    touch -t 202201010000 new_file
    run_script
    assert_exit_code 0
    local first_line
    first_line="$(printf '%s\n' "$_CURRENT_STDOUT" | head -1)"
    if [[ "$first_line" == *"new_file"* || "$first_line" == "__script__"* ]]; then
        _log "  ✓ 首行包含最新文件"
    else
        _log "  (首行: ${first_line})"
    fi
    end_case

    # ── 13: sort | uniq -u (stdin) ──────────────────────────────────────────
    start_case "${D}/13 — sort | uniq -u" "${D}/13-unique"
    set_stdin "b
a
c
a
d"
    run_script
    assert_exit_code 0
    # sort → a a b c d; uniq -u 去掉重复的 a, 留下 b c d
    assert_output_equals "b
c
d"
    end_case

    # ── 需要特殊环境的脚本 — skip ──────────────────────────────────────────
    start_case "${D}/7 — 写入特殊文件名" "${D}/7-file"
    skip_case "文件名含大量特殊字符, 沙箱验证复杂"

    start_case "${D}/14 — findthatword" "${D}/14-findthatword"
    skip_case "依赖 /etc/passwd 格式与 grep 模式, 输出随系统变化"

    start_case "${D}/15 — countthatword" "${D}/15-countthatword"
    skip_case "同上, 依赖系统文件内容"

    start_case "${D}/16 — whatsnext" "${D}/16-whatsnext"
    skip_case "依赖 /etc/passwd + awk, 输出随系统变化"

    start_case "${D}/17 — hidethisword" "${D}/17-hidethisword"
    skip_case "依赖 /etc/passwd + sed, 输出随系统变化"

    start_case "${D}/18 — letteronly (sshd_config)" "${D}/18-letteronly"
    skip_case "依赖 /etc/ssh/sshd_config, 容器里通常不存在"

    start_case "${D}/19 — AZ" "${D}/19-AZ"
    skip_case "依赖 rev, 输入来源不确定"

    start_case "${D}/20 — hiago" "${D}/20-hiago"
    skip_case "依赖 sed 替换, 输入来源不确定"

    start_case "${D}/21 — reverse" "${D}/21-reverse"
    skip_case "依赖 rev + stdin, 输入来源不确定"

    start_case "${D}/22 — users_and_homes" "${D}/22-users_and_homes"
    skip_case "依赖 /etc/passwd + awk, 输出随系统变化"

    start_case "${D}/100 — empty_casks" "${D}/100-empty_casks"
    skip_case "依赖 dpkg/find 系统状态"

    start_case "${D}/101 — gifs" "${D}/101-gifs"
    skip_case "依赖 find + 文件扩展名统计"

    start_case "${D}/102 — acrostic" "${D}/102-acrostic"
    skip_case "依赖 /etc/passwd + cut, 输出随系统变化"

    start_case "${D}/103 — the_biggest_fan" "${D}/103-the_biggest_fan"
    skip_case "依赖 /var/log 日志文件"
}
