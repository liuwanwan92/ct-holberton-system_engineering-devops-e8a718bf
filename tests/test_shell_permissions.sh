#!/usr/bin/env bash
# tests/test_shell_permissions.sh — 0x01-shell_permissions 验收用例
#
# chmod / touch / mkdir -m 无需 root 即可在 Linux 上测试;
# chown / chgrp / su 需要真实用户或 root, 以 skip_case 标注.
# 在非 Linux 平台 (Windows/MSYS2) 上, chmod 无实际效果, 相关用例自动跳过.

test_shell_permissions() {
    local D="0x01-shell_permissions"
    local _is_linux=false
    [[ "$(uname -s)" == Linux ]] && _is_linux=true

    # ── 1: whoami ───────────────────────────────────────────────────────────
    start_case "${D}/1 — whoami" "${D}/1-who_am_i"
    run_script
    assert_exit_code 0
    assert_output_equals "$(whoami)"
    end_case

    # ── 2: groups ───────────────────────────────────────────────────────────
    start_case "${D}/2 — groups" "${D}/2-groups"
    if ! $_is_linux; then
        skip_case "非 Linux 平台: groups 无法解析组名"
    else
        run_script
        assert_exit_code 0
        if [[ -n "$_CURRENT_STDOUT" ]]; then
            _log "  ✓ groups 输出非空"
        else
            _ASSERT_FAILED=1; _log "  ✗ groups 输出为空"
        fi
        end_case
    fi

    # ── 4: touch hello ──────────────────────────────────────────────────────
    start_case "${D}/4 — touch hello" "${D}/4-empty"
    run_script
    assert_exit_code 0
    assert_file_exists "hello"
    end_case

    # ── chmod 用例 (仅 Linux) ──────────────────────────────────────────────
    local _chmod_cases=(
        "5|5-execute|chmod u+x hello|744"
        "6|6-multiple_permissions|chmod ug+x,o+r hello|754"
        "7|7-everybody|chmod a+x hello|755"
        "8|8-James_Bond|chmod 007 hello|007"
        "9|9-John_Doe|chmod 753 hello|753"
    )

    for _entry in "${_chmod_cases[@]}"; do
        IFS='|' read -r _num _script _desc _expected <<< "$_entry"
        start_case "${D}/${_num} — ${_desc}" "${D}/${_script}"
        if ! $_is_linux; then
            skip_case "非 Linux 平台: chmod 无实际效果"
        else
            touch hello; chmod 644 hello
            run_script
            assert_exit_code 0
            assert_file_perm "$_expected" "hello"
            end_case
        fi
    done

    # ── 10: chmod --reference=olleh hello ───────────────────────────────────
    start_case "${D}/10 — chmod --reference=olleh hello" "${D}/10-mirror_permissions"
    if ! $_is_linux; then
        skip_case "非 Linux 平台: chmod 无实际效果"
    else
        touch hello; chmod 644 hello
        touch olleh; chmod 777 olleh
        run_script
        assert_exit_code 0
        assert_file_perm "777" "hello"
        end_case
    fi

    # ── 11: chmod a+X * ────────────────────────────────────────────────────
    start_case "${D}/11 — chmod a+X * (仅目录)" "${D}/11-directories_permissions"
    if ! $_is_linux; then
        skip_case "非 Linux 平台: chmod 无实际效果"
    else
        mkdir -p testdir; touch testfile
        run_script
        assert_exit_code 0
        local dperm
        dperm="$(stat -c '%a' testdir 2>/dev/null || stat -f '%Lp' testdir 2>/dev/null)"
        if [[ "$dperm" == *1* || "$dperm" == *5* || "$dperm" == *7* ]]; then
            _log "  ✓ 目录 testdir 获得 x 位 (${dperm})"
        else
            _ASSERT_FAILED=1; _log "  ✗ 目录 testdir 未获得 x 位 (${dperm})"
        fi
        local fperm
        fperm="$(stat -c '%a' testfile 2>/dev/null || stat -f '%Lp' testfile 2>/dev/null)"
        if [[ "$fperm" != *1* && "$fperm" != *3* && "$fperm" != *5* && "$fperm" != *7* ]]; then
            _log "  ✓ 文件 testfile 未获得 x 位 (${fperm})"
        else
            _ASSERT_FAILED=1; _log "  ✗ 文件 testfile 不应有 x 位 (${fperm})"
        fi
        end_case
    fi

    # ── 12: mkdir -m 751 dir_holberton ──────────────────────────────────────
    start_case "${D}/12 — mkdir -m 751 dir_holberton" "${D}/12-directory_permissions"
    if ! $_is_linux; then
        skip_case "非 Linux 平台: mkdir -m 权限不生效"
    else
        run_script
        assert_exit_code 0
        assert_dir_exists "dir_holberton"
        assert_file_perm "751" "dir_holberton"
        end_case
    fi

    # ── 需要 root / 真实用户的脚本 — skip ──────────────────────────────────
    start_case "${D}/0 — su betty" "${D}/0-iam_betty"
    skip_case "交互式 su, 需要 betty 用户 + root"

    start_case "${D}/3 — chown betty hello" "${D}/3-new_owner"
    skip_case "需要 betty 用户 + root"

    start_case "${D}/13 — chgrp holberton hello" "${D}/13-change_group"
    skip_case "需要 holberton 组 + root"

    start_case "${D}/14 — chown -R betty:holberton ./" "${D}/14-change_owner_and_group"
    skip_case "需要 betty 用户 + holberton 组 + root"

    start_case "${D}/15 — chown -h betty:holberton _hello" "${D}/15-symbolic_link_permissions"
    skip_case "需要 betty 用户 + holberton 组 + root"

    start_case "${D}/16 — chown betty --from=guillaume hello" "${D}/16-if_only"
    skip_case "需要 betty/guillaume 用户 + root"
}
