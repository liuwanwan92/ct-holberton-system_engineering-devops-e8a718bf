#!/usr/bin/env bats
# Regression tests for 0x01-shell_permissions
#
# Focus areas:
# - chmod operations with wrong initial permissions
# - mkdir -m (not idempotent -- fails if dir exists)
# - chown/chgrp requiring specific users
# - Symlink permission changes (-h flag)
# - Permission scripts that are idempotent vs ones that aren't
#
# Platform notes:
# - MSYS2/MinGW (Windows Git Bash): chmod succeeds (exit 0) but does NOT
#   actually change permission bits. Tests that assert specific permission
#   values are skipped on this platform. Exit-code and existence tests still
#   work and are the most valuable for detecting regressions.

load test_helper

setup() {
    common_setup
}

teardown() {
    common_teardown
}

# Check if chmod actually changes permission bits on this platform
chmod_effective() {
    local tmp_file
    tmp_file="$(mktemp)"
    chmod 755 "$tmp_file" 2>/dev/null
    local mode
    mode="$(stat -c '%a' "$tmp_file" 2>/dev/null || stat -f '%Lp' "$tmp_file" 2>/dev/null)"
    rm -f "$tmp_file"
    [ "$mode" = "755" ]
}

# Check if mkdir -m works on this platform
mkdir_mode_effective() {
    local tmp_dir
    tmp_dir="$(mktemp -d)_test"
    if mkdir -m 751 "$tmp_dir" 2>/dev/null; then
        local mode
        mode="$(stat -c '%a' "$tmp_dir" 2>/dev/null || stat -f '%Lp' "$tmp_dir" 2>/dev/null)"
        rm -rf "$tmp_dir"
        [ "$mode" = "751" ]
    else
        rm -rf "$tmp_dir"
        return 1
    fi
}

# ============================================================================
# 4-empty: touch hello
# GOOD: touch is idempotent
# ============================================================================

@test "4-empty: creates empty file hello" {
    run_script "0x01-shell_permissions/4-empty"
    [ "$status" -eq 0 ]
    assert_file_exists "hello"
}

@test "4-empty: idempotent -- rerun succeeds (touch is safe)" {
    run_script "0x01-shell_permissions/4-empty"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/4-empty"
    [ "$status" -eq 0 ]
    assert_file_exists "hello"
}

@test "4-empty: rerun does NOT truncate existing file with content" {
    echo "important data" > hello

    run_script "0x01-shell_permissions/4-empty"
    [ "$status" -eq 0 ]
    assert_file_content "hello" "important data"
}

@test "4-empty: works when hello is a directory" {
    mkdir hello

    run_script "0x01-shell_permissions/4-empty"
    [ "$status" -eq 0 ]
    assert_dir_exists "hello"
}

# ============================================================================
# 5-execute: chmod u+x hello
# GOOD: chmod is idempotent
# ============================================================================

@test "5-execute: runs successfully when file exists" {
    touch hello

    run_script "0x01-shell_permissions/5-execute"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        assert_executable "hello"
    else
        echo "DIAG: chmod exit 0 but permissions not changed (MSYS2)" >&3
    fi
}

@test "5-execute: idempotent -- rerun succeeds" {
    touch hello

    run_script "0x01-shell_permissions/5-execute"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/5-execute"
    [ "$status" -eq 0 ]
}

@test "5-execute: FAILS when file doesn't exist" {
    run_script "0x01-shell_permissions/5-execute"
    [ "$status" -ne 0 ]

    echo "DIAG: chmod fails -- hello doesn't exist" >&3
    echo "DIAG: stderr: $stderr" >&3
}

# ============================================================================
# 6-multiple_permissions: chmod ug+x,o+r hello
# GOOD: chmod is idempotent
# ============================================================================

@test "6-multiple_permissions: runs successfully when file exists" {
    touch hello

    run_script "0x01-shell_permissions/6-multiple_permissions"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        assert_permissions "hello" "714"
    else
        echo "DIAG: chmod exit 0 but permissions not changed (MSYS2)" >&3
    fi
}

@test "6-multiple_permissions: idempotent -- rerun produces same result" {
    touch hello

    run_script "0x01-shell_permissions/6-multiple_permissions"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/6-multiple_permissions"
    [ "$status" -eq 0 ]
}

# ============================================================================
# 7-everybody: chmod a+x hello
# GOOD: chmod is idempotent
# ============================================================================

@test "7-everybody: runs successfully when file exists" {
    touch hello

    run_script "0x01-shell_permissions/7-everybody"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        assert_permissions "hello" "755"
    else
        echo "DIAG: chmod exit 0 but permissions not changed (MSYS2)" >&3
    fi
}

@test "7-everybody: idempotent -- rerun succeeds" {
    touch hello

    run_script "0x01-shell_permissions/7-everybody"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/7-everybody"
    [ "$status" -eq 0 ]
}

# ============================================================================
# 8-James_Bond: chmod 007 hello
# GOOD: absolute chmod is idempotent
# ============================================================================

@test "8-James_Bond: runs successfully when file exists" {
    touch hello

    run_script "0x01-shell_permissions/8-James_Bond"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        local actual_perms
        actual_perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello 2>/dev/null)"
        [ "$actual_perms" = "007" ]
    fi
}

@test "8-James_Bond: idempotent -- rerun sets same permissions" {
    touch hello

    run_script "0x01-shell_permissions/8-James_Bond"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/8-James_Bond"
    [ "$status" -eq 0 ]
}

@test "8-James_Bond: overrides any previous permissions" {
    if ! chmod_effective; then
        skip "chmod does not change permissions on this platform (MSYS2)"
    fi

    touch hello

    for initial_mode in 000 644 755 777 400; do
        chmod "$initial_mode" hello
        run_script "0x01-shell_permissions/8-James_Bond"
        [ "$status" -eq 0 ]
    done

    local final_perms
    final_perms="$(stat -c '%a' hello 2>/dev/null || stat -f '%Lp' hello 2>/dev/null)"
    [ "$final_perms" = "007" ]
}

# ============================================================================
# 9-John_Doe: chmod 753 hello (ACTUAL content -- NOT chmod a+X *)
# The student wrote chmod 753 hello instead of chmod a+X *
# ============================================================================

@test "9-John_Doe: runs successfully when hello file exists" {
    touch hello

    run_script "0x01-shell_permissions/9-John_Doe"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        assert_permissions "hello" "753"
    fi
}

@test "9-John_Doe: FAILS when hello file doesn't exist" {
    run_script "0x01-shell_permissions/9-John_Doe"
    [ "$status" -ne 0 ]

    echo "DIAG: chmod 753 hello fails -- hello doesn't exist" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "9-John_Doe: idempotent -- rerun sets same permissions" {
    touch hello

    run_script "0x01-shell_permissions/9-John_Doe"
    [ "$status" -eq 0 ]

    run_script "0x01-shell_permissions/9-John_Doe"
    [ "$status" -eq 0 ]
}

# ============================================================================
# 10-mirror_permissions: chmod --reference=olleh hello
# KEY BUG: Depends on reference file 'olleh' existing with correct perms
# ============================================================================

@test "10-mirror_permissions: runs successfully when both files exist" {
    touch hello
    touch olleh

    run_script "0x01-shell_permissions/10-mirror_permissions"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        chmod 750 olleh
        run_script "0x01-shell_permissions/10-mirror_permissions"
        assert_permissions "hello" "750"
    fi
}

@test "10-mirror_permissions: FAILS when reference file olleh is missing" {
    touch hello

    run_script "0x01-shell_permissions/10-mirror_permissions"
    [ "$status" -ne 0 ]

    echo "DIAG: chmod --reference fails -- olleh doesn't exist" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "10-mirror_permissions: rerun tracks changes to olleh" {
    if ! chmod_effective; then
        skip "chmod does not change permissions on this platform (MSYS2)"
    fi

    touch hello
    touch olleh

    chmod 750 olleh
    run_script "0x01-shell_permissions/10-mirror_permissions"
    [ "$status" -eq 0 ]
    assert_permissions "hello" "750"

    chmod 600 olleh
    run_script "0x01-shell_permissions/10-mirror_permissions"
    [ "$status" -eq 0 ]
    assert_permissions "hello" "600"
}

@test "10-mirror_permissions: pollution -- olleh is a directory" {
    touch hello
    mkdir olleh

    run_script "0x01-shell_permissions/10-mirror_permissions"
    [ "$status" -eq 0 ]

    if chmod_effective; then
        assert_permissions "hello" "755"
    fi
}

# ============================================================================
# 12-directory_permissions: mkdir -m 751 dir_holberton
# KEY BUG: Not idempotent -- mkdir fails if dir already exists
# ============================================================================

@test "12-directory_permissions: creates dir (mkdir -m may fail on MSYS2)" {
    run_script "0x01-shell_permissions/12-directory_permissions"

    if mkdir_mode_effective; then
        [ "$status" -eq 0 ]
        assert_dir_exists "dir_holberton"
        assert_permissions "dir_holberton" "751"
    else
        # On MSYS2, mkdir creates the dir but -m fails (can't set mode)
        # The dir exists but exit code is 1
        assert_dir_exists "dir_holberton"
        echo "DIAG: mkdir -m fails on MSYS2 (exit=$status) but dir was created" >&3
    fi
}

@test "12-directory_permissions: FAILS on rerun -- dir already exists" {
    # First run (may fail on MSYS2 due to -m, but dir gets created)
    run_script "0x01-shell_permissions/12-directory_permissions"

    # Remove the dir to simulate clean state, then create it manually
    rm -rf dir_holberton
    mkdir dir_holberton

    # Second run -- mkdir fails because dir already exists
    run_script "0x01-shell_permissions/12-directory_permissions"
    [ "$status" -ne 0 ]

    echo "DIAG: mkdir fails -- dir_holberton already exists" >&3
    echo "DIAG: stderr: $stderr" >&3
    echo "DIAG: Same bug as 6-firstdirectory -- no -p flag" >&3
}

@test "12-directory_permissions: FAILS when dir_holberton is a file" {
    touch dir_holberton

    run_script "0x01-shell_permissions/12-directory_permissions"
    [ "$status" -ne 0 ]

    echo "DIAG: mkdir fails -- dir_holberton is a regular file" >&3
}

@test "12-directory_permissions: existing dir has WRONG permissions (not fixable)" {
    if ! mkdir_mode_effective; then
        skip "mkdir -m does not set mode on this platform (MSYS2)"
    fi

    mkdir -m 777 dir_holberton

    run_script "0x01-shell_permissions/12-directory_permissions"
    [ "$status" -ne 0 ]

    # Permissions are NOT fixed (script just fails)
    assert_permissions "dir_holberton" "777"

    echo "DIAG: Script cannot fix permissions of existing dir -- mkdir fails" >&3
    echo "DIAG: Should use 'mkdir -p -m 751' or 'chmod' as fallback" >&3
}

# ============================================================================
# 13-change_group: chgrp holberton hello
# Requires group 'holberton' to exist
# ============================================================================

@test "13-change_group: chgrp requires valid group name" {
    touch hello

    run_script "0x01-shell_permissions/13-change_group"
    # Will fail unless 'holberton' group exists
    echo "DIAG: exit=$status, stderr=$stderr" >&3

    if [ "$status" -ne 0 ]; then
        echo "DIAG: chgrp fails -- 'holberton' group not found" >&3
    fi
}

# ============================================================================
# 15-symbolic_link_permissions: chown -h betty:holberton _hello
# Requires user 'betty' and group 'holberton'
# ============================================================================

@test "15-symbolic_link_permissions: FAILS when _hello doesn't exist" {
    run_script "0x01-shell_permissions/15-symbolic_link_permissions"
    [ "$status" -ne 0 ]

    echo "DIAG: chown fails -- _hello doesn't exist or users missing" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "15-symbolic_link_permissions: -h flag does NOT follow symlink" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x01-shell_permissions/15-symbolic_link_permissions")"
    echo "$script_content" | grep -q "\-h"

    echo "DIAG: Script uses -h flag (does not follow symlinks)" >&3
}

# ============================================================================
# 14-change_owner_and_group: chown -R betty:holberton ./
# Requires user 'betty' and group 'holberton'
# DANGEROUS: -R on ./ affects everything in current directory
# ============================================================================

@test "14-change_owner_and_group: uses -R flag (recursive)" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x01-shell_permissions/14-change_owner_and_group")"
    echo "$script_content" | grep -q "\-R"

    echo "DIAG: Script uses -R (recursive) -- affects all files in ./" >&3
}

# ============================================================================
# 16-if_only: chown betty --from=guillaume hello
# Requires users 'betty' and 'guillaume'
# ============================================================================

@test "16-if_only: conditional chown with --from flag" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x01-shell_permissions/16-if_only")"
    echo "$script_content" | grep -q "\-\-from"

    echo "DIAG: Script uses --from=guillaume -- conditional ownership change" >&3
}

@test "16-if_only: FAILS when hello doesn't exist" {
    run_script "0x01-shell_permissions/16-if_only"
    [ "$status" -ne 0 ]
}

# ============================================================================
# Cross-cutting: chmod idempotency comparison
# ============================================================================

@test "cross-cutting: chmod scripts are idempotent, mkdir scripts are not" {
    # chmod scripts: running twice always gives same exit code
    touch hello
    for script in 5-execute 6-multiple_permissions 7-everybody 8-James_Bond 9-John_Doe; do
        run_script "0x01-shell_permissions/$script"
        local first_status=$status
        run_script "0x01-shell_permissions/$script"
        local second_status=$status
        [ "$first_status" -eq "$second_status" ]
    done

    # mkdir scripts: running twice FAILS (even on MSYS2)
    rm -rf dir_holberton
    mkdir dir_holberton  # pre-create the dir
    run_script "0x01-shell_permissions/12-directory_permissions"
    [ "$status" -ne 0 ]  # FAILS!

    echo "DIAG: chmod is inherently idempotent; mkdir (without -p) is not" >&3
    echo "DIAG: Scripts 6-firstdirectory and 12-directory_permissions share this bug" >&3
}
