#!/usr/bin/env bash
# tests/test_shell_basics.sh — 0x00-shell_basics 验收用例
#
# 只覆盖无需 root / 特殊用户即可在干净 Ubuntu 容器里运行的脚本.
# 需要 root 或特殊环境的脚本以 skip_case 标注.

test_shell_basics() {
    local D="0x00-shell_basics"

    # ── 0: pwd ──────────────────────────────────────────────────────────────
    start_case "${D}/0 — pwd 输出当前目录" "${D}/0-current_working_directory"
    run_script
    assert_output_equals "$(pwd)"
    end_case

    # ── 1: ls ───────────────────────────────────────────────────────────────
    # 空沙箱里 ls 无输出 (只有 __script__ 符号链接, ls 不带 -a 也显示, 所以有输出)
    start_case "${D}/1 — ls 列出当前目录" "${D}/1-listit"
    run_script
    assert_exit_code 0
    assert_output_contains "__script__"
    end_case

    # ── 2: cd (回家目录) ─────────────────────────────────────────────────────
    # cd 只影响子 shell, 脚本自身无输出; 只验证退出码.
    start_case "${D}/2 — cd 不带参数" "${D}/2-bring_me_home"
    run_script
    assert_exit_code 0
    assert_output_empty
    end_case

    # ── 3: ls -l ────────────────────────────────────────────────────────────
    start_case "${D}/3 — ls -l 包含脚本链接" "${D}/3-listfiles"
    run_script
    assert_exit_code 0
    assert_output_contains "__script__"
    end_case

    # ── 4: ls -al ───────────────────────────────────────────────────────────
    start_case "${D}/4 — ls -al 显示隐藏条目" "${D}/4-listmorefiles"
    run_script
    assert_exit_code 0
    assert_output_contains "."
    assert_output_contains "__script__"
    end_case

    # ── 5: ls -anl (数字 UID) ──────────────────────────────────────────────
    start_case "${D}/5 — ls -anl 显示数字 ID" "${D}/5-listfilesdigitonly"
    run_script
    assert_exit_code 0
    assert_output_contains "__script__"
    end_case

    # ── 6: mkdir /tmp/holberton ─────────────────────────────────────────────
    start_case "${D}/6 — 创建 /tmp/holberton" "${D}/6-firstdirectory"
    rm -rf /tmp/holberton 2>/dev/null || true
    run_script
    assert_exit_code 0
    if [[ -d /tmp/holberton ]]; then
        _log "  ✓ /tmp/holberton 已创建"
    else
        _ASSERT_FAILED=1
        _log "  ✗ /tmp/holberton 未创建"
    fi
    end_case

    # ── 10: cd - ────────────────────────────────────────────────────────────
    # 非交互 shell 里 OLDPWD 通常未设置, cd - 可能报错到 stderr 但不影响退出码.
    start_case "${D}/10 — cd - 回上一级" "${D}/10-back"
    run_script
    assert_exit_code 0
    end_case

    # ── 13: ln -s /bin/ls __ls__ ────────────────────────────────────────────
    start_case "${D}/13 — 创建符号链接 __ls__" "${D}/13-symbolic_link"
    rm -f __ls__ 2>/dev/null || true  # 防止沙箱里残留
    run_script
    assert_exit_code 0
    # 在 Linux 容器里用 assert_is_symlink; Windows/MSYS2 下 ln -s 是复制,
    # 退化为 assert_file_exists 以避免开发环境差异导致误报.
    if [[ "$(uname -s)" == Linux ]]; then
        assert_is_symlink "__ls__"
    else
        assert_file_exists "__ls__"
    fi
    end_case

    # ── 16: rm *~ ───────────────────────────────────────────────────────────
    start_case "${D}/16 — 清理 emacs 备份 *~" "${D}/16-clean_emacs"
    touch "foo.c" "foo.c~" "bar.h~"
    run_script
    assert_exit_code 0
    assert_file_exists "foo.c"
    assert_file_not_exists "foo.c~"
    assert_file_not_exists "bar.h~"
    end_case

    # ── 17: mkdir -p welcome/to/holberton ───────────────────────────────────
    start_case "${D}/17 — 创建嵌套目录" "${D}/17-tree"
    run_script
    assert_exit_code 0
    assert_dir_exists "welcome/to/holberton"
    end_case

    # ── 18: ls -ampv ────────────────────────────────────────────────────────
    start_case "${D}/18 — ls 逗号分隔" "${D}/18-commas"
    run_script
    assert_exit_code 0
    # -m 输出逗号分隔, -p 目录后加 /
    assert_output_contains "."
    end_case

    # ── 需要特殊环境的脚本 — skip ──────────────────────────────────────────
    start_case "${D}/7 — mv /tmp/betty → /tmp/holberton" "${D}/7-movethatfile"
    skip_case "操作固定路径 /tmp, 批量运行时容易与 6/8/9 互相污染"

    start_case "${D}/8 — rm /tmp/holberton/betty" "${D}/8-firstdelete"
    skip_case "依赖 /tmp 固定路径, 与 6/7/9 耦合"

    start_case "${D}/9 — rmdir /tmp/holberton" "${D}/9-firstdirdeletion"
    skip_case "依赖 /tmp 固定路径, 与 6/7/8 耦合"

    start_case "${D}/11 — ls -al . .. /boot" "${D}/11-lists"
    skip_case "依赖 /boot 可读, 容器里通常无此目录"

    start_case "${D}/12 — file /tmp/iamafile" "${D}/12-file_type"
    skip_case "需要预设 /tmp/iamafile, 且 file 命令输出随系统变化"

    start_case "${D}/14 — cp -u *.html .." "${D}/14-copy_html"
    skip_case "向父目录写文件, 不适合隔离沙箱"

    start_case "${D}/15 — mv [[:upper:]]* /tmp/u/" "${D}/15-lets_move"
    skip_case "需要预设 /tmp/u/ 目录, 且向沙箱外写文件"
}
