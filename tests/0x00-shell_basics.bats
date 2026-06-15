#!/usr/bin/env bats
# Regression tests for 0x00-shell_basics
#
# Focus areas:
# - Scripts that fail on rerun due to leftover state (mkdir, ln, mv, rm)
# - Scripts sensitive to current working directory
# - Chain dependencies (6 -> 7 -> 8 -> 9)
# - Glob expansion edge cases (rm *~, cp *.html)
#
# Platform notes:
# - MSYS2/MinGW (Windows Git Bash): ln -s copies the file instead of creating
#   a symlink. Symlink tests adapt to this by checking file existence rather
#   than symlink-specific properties.

load test_helper

setup() {
    common_setup
}

teardown() {
    # Clean up /tmp artifacts from any test
    rm -rf /tmp/holberton /tmp/betty 2>/dev/null || true
    common_teardown
}

# Detect whether ln -s actually creates symlinks on this platform
# On MSYS2/MinGW, ln -s copies the file instead of creating a symlink.
# We test with a small file so the copy doesn't waste time/space.
symlinks_supported() {
    local tmp_target tmp_link
    tmp_target="$(mktemp -u)_target"
    tmp_link="$(mktemp -u)_link"
    touch "$tmp_target"
    local result=1
    if ln -s "$tmp_target" "$tmp_link" 2>/dev/null; then
        if [ -L "$tmp_link" ]; then
            result=0
        fi
    fi
    rm -f "$tmp_target" "$tmp_link"
    return "$result"
}

# ============================================================================
# 6-firstdirectory: mkdir /tmp/holberton
# KEY BUG: Not idempotent -- fails if /tmp/holberton already exists
# ============================================================================

@test "6-firstdirectory: creates /tmp/holberton from scratch" {
    rm -rf /tmp/holberton

    run_script "0x00-shell_basics/6-firstdirectory"
    [ "$status" -eq 0 ]
    assert_dir_exists /tmp/holberton

    rm -rf /tmp/holberton
}

@test "6-firstdirectory: FAILS on rerun -- directory already exists" {
    # KEY REGRESSION: mkdir without -p returns 1 when dir exists
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton

    run_script "0x00-shell_basics/6-firstdirectory"
    [ "$status" -ne 0 ]

    echo "DIAG: mkdir without -p is not idempotent" >&3
    echo "DIAG: stderr: $stderr" >&3

    rm -rf /tmp/holberton
}

@test "6-firstdirectory: leftover non-empty dir from prior failed exercise" {
    # Simulate: exercise 7 ran but 8/9 didn't, leaving files behind
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/holberton/betty
    touch /tmp/holberton/leftover_from_prev_run

    run_script "0x00-shell_basics/6-firstdirectory"
    [ "$status" -ne 0 ]

    # Verify pollution is still there (script didn't destroy it)
    assert_file_exists /tmp/holberton/leftover_from_prev_run

    rm -rf /tmp/holberton
}

# ============================================================================
# 7-movethatfile: mv /tmp/betty /tmp/holberton
# KEY BUG: Depends on exercise 6 having run first, and /tmp/betty existing
# ============================================================================

@test "7-movethatfile: moves betty into holberton (fresh setup)" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/betty

    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -eq 0 ]
    assert_file_exists /tmp/holberton/betty
    assert_file_not_exists /tmp/betty

    rm -rf /tmp/holberton /tmp/betty
}

@test "7-movethatfile: FAILS when /tmp/betty was already moved (rerun)" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/holberton/betty
    # /tmp/betty does NOT exist (was moved in first run)

    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -ne 0 ]

    echo "DIAG: Cannot mv /tmp/betty -- already moved in a previous run" >&3
    echo "DIAG: stderr: $stderr" >&3

    rm -rf /tmp/holberton /tmp/betty
}

@test "7-movethatfile: SIDE EFFECT when /tmp/holberton missing -- renames betty" {
    # When /tmp/holberton doesn't exist as a directory, mv RENAMES betty to holberton
    # This is a silent side-effect: betty becomes a file named holberton
    rm -rf /tmp/holberton
    echo "original_content" > /tmp/betty

    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -eq 0 ]

    # betty was RENAMED to /tmp/holberton (a regular file, not a directory!)
    assert_file_exists /tmp/holberton
    assert_file_not_exists /tmp/betty

    # This is a hidden trap: /tmp/holberton is now a FILE, so exercises 8/9 fail
    echo "DIAG: mv renamed betty -> /tmp/holberton (file, not dir!)" >&3
    echo "DIAG: Exercise 8 (rm /tmp/holberton/betty) will fail on this" >&3
    echo "DIAG: Exercise 9 (rmdir /tmp/holberton) will also fail" >&3

    rm -rf /tmp/holberton /tmp/betty
}

@test "7-movethatfile: FAILS on rerun -- betty consumed by first run" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/betty

    # First run succeeds
    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -eq 0 ]

    # Second run fails
    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -ne 0 ]

    echo "DIAG: Second run fails -- /tmp/betty consumed by first run" >&3

    rm -rf /tmp/holberton /tmp/betty
}

# ============================================================================
# 8-firstdelete: rm /tmp/holberton/betty
# KEY BUG: Depends on exercise 7; fails if file already deleted
# ============================================================================

@test "8-firstdelete: removes betty from holberton (fresh setup)" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/holberton/betty

    run_script "0x00-shell_basics/8-firstdelete"
    [ "$status" -eq 0 ]
    assert_file_not_exists /tmp/holberton/betty

    rm -rf /tmp/holberton
}

@test "8-firstdelete: FAILS on rerun -- file already deleted" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton

    run_script "0x00-shell_basics/8-firstdelete"
    [ "$status" -ne 0 ]

    echo "DIAG: rm fails -- betty already deleted" >&3
    echo "DIAG: stderr: $stderr" >&3

    rm -rf /tmp/holberton
}

@test "8-firstdelete: FAILS when /tmp/holberton is a file (exercise 7 trap)" {
    # Exercise 7 renamed betty to holberton (file, not dir)
    rm -rf /tmp/holberton
    echo "i_am_a_file" > /tmp/holberton

    run_script "0x00-shell_basics/8-firstdelete"
    [ "$status" -ne 0 ]

    echo "DIAG: /tmp/holberton is a file, not a dir -- rm path fails" >&3
    echo "DIAG: stderr: $stderr" >&3

    rm -rf /tmp/holberton
}

@test "8-firstdelete: FAILS when /tmp/holberton doesn't exist" {
    rm -rf /tmp/holberton

    run_script "0x00-shell_basics/8-firstdelete"
    [ "$status" -ne 0 ]

    rm -rf /tmp/holberton
}

# ============================================================================
# 9-firstdirdeletion: rmdir /tmp/holberton
# KEY BUG: Depends on exercise 8; fails if dir not empty or missing
# ============================================================================

@test "9-firstdirdeletion: removes empty holberton dir (fresh setup)" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton

    run_script "0x00-shell_basics/9-firstdirdeletion"
    [ "$status" -eq 0 ]
    assert_dir_not_exists /tmp/holberton
}

@test "9-firstdirdeletion: FAILS on rerun -- dir already removed" {
    rm -rf /tmp/holberton

    run_script "0x00-shell_basics/9-firstdirdeletion"
    [ "$status" -ne 0 ]

    echo "DIAG: rmdir fails -- /tmp/holberton doesn't exist" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "9-firstdirdeletion: FAILS when dir not empty (exercise 8 not run)" {
    rm -rf /tmp/holberton
    mkdir -p /tmp/holberton
    touch /tmp/holberton/betty

    run_script "0x00-shell_basics/9-firstdirdeletion"
    [ "$status" -ne 0 ]

    echo "DIAG: rmdir fails -- dir not empty (exercise 8 not run)" >&3
    echo "DIAG: stderr: $stderr" >&3

    rm -rf /tmp/holberton
}

@test "9-firstdirdeletion: chain 6->7->8->9 works end-to-end" {
    rm -rf /tmp/holberton /tmp/betty

    run_script "0x00-shell_basics/6-firstdirectory"
    [ "$status" -eq 0 ]
    assert_dir_exists /tmp/holberton

    touch /tmp/betty
    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -eq 0 ]
    assert_file_exists /tmp/holberton/betty

    run_script "0x00-shell_basics/8-firstdelete"
    [ "$status" -eq 0 ]
    assert_file_not_exists /tmp/holberton/betty

    run_script "0x00-shell_basics/9-firstdirdeletion"
    [ "$status" -eq 0 ]
    assert_dir_not_exists /tmp/holberton
}

@test "9-firstdirdeletion: chain 6->7->8->9 FAILS on immediate rerun" {
    rm -rf /tmp/holberton /tmp/betty

    # First run of full chain
    run_script "0x00-shell_basics/6-firstdirectory" && \
        touch /tmp/betty && \
        run_script "0x00-shell_basics/7-movethatfile" && \
        run_script "0x00-shell_basics/8-firstdelete" && \
        run_script "0x00-shell_basics/9-firstdirdeletion"

    # Rerun from step 6 -- step 6 succeeds (dir was removed)
    run_script "0x00-shell_basics/6-firstdirectory"
    [ "$status" -eq 0 ]

    # Step 7 fails: /tmp/betty doesn't exist
    run_script "0x00-shell_basics/7-movethatfile"
    [ "$status" -ne 0 ]

    echo "DIAG: Chain rerun fails at step 7 -- /tmp/betty was consumed" >&3

    rm -rf /tmp/holberton /tmp/betty
}

# ============================================================================
# 13-symbolic_link: ln -s /bin/ls __ls__
# KEY BUG: Not idempotent -- fails if __ls__ already exists
# ============================================================================

@test "13-symbolic_link: creates __ls__ from scratch" {
    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -eq 0 ]

    if symlinks_supported; then
        assert_symlink_exists "__ls__"
        assert_symlink_target "__ls__" "/bin/ls"
    else
        # On MSYS2, ln -s copies the file; __ls__ exists as regular file
        assert_file_exists "__ls__"
        echo "DIAG: MSYS2 -- ln -s copied /bin/ls instead of symlink" >&3
    fi
}

@test "13-symbolic_link: FAILS on rerun -- __ls__ already exists" {
    # First run
    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -eq 0 ]

    # Second run -- should fail regardless of platform
    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -ne 0 ]

    echo "DIAG: ln -s fails -- __ls__ already exists" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "13-symbolic_link: FAILS when regular file __ls__ already exists" {
    touch "__ls__"

    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -ne 0 ]

    echo "DIAG: ln -s fails -- __ls__ is a regular file" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "13-symbolic_link: FAILS when broken symlink __ls__ exists" {
    if ! symlinks_supported; then
        skip "Symlinks not fully supported on this platform (MSYS2)"
    fi

    ln -s /nonexistent/target "__ls__"

    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -ne 0 ]

    echo "DIAG: ln -s fails -- broken symlink __ls__ already present" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "13-symbolic_link: works from any starting directory" {
    mkdir -p subdir
    cd subdir

    run_script "0x00-shell_basics/13-symbolic_link"
    [ "$status" -eq 0 ]

    # __ls__ should exist in subdir (current dir at time of execution)
    if symlinks_supported; then
        assert_symlink_exists "__ls__"
    else
        assert_file_exists "__ls__"
    fi
}

# ============================================================================
# 14-copy_html: cp -u *.html ..
# KEY BUG: Glob expansion, relative path "..", -u flag behavior
# ============================================================================

@test "14-copy_html: copies html files to parent directory" {
    mkdir -p subdir
    cd subdir
    echo "<html>test1</html>" > page1.html
    echo "<html>test2</html>" > page2.html

    run_script "0x00-shell_basics/14-copy_html"
    [ "$status" -eq 0 ]
    assert_file_exists "../page1.html"
    assert_file_exists "../page2.html"
}

@test "14-copy_html: rerun succeeds when html files still present" {
    mkdir -p subdir
    cd subdir
    echo "<html>test1</html>" > page1.html

    run_script "0x00-shell_basics/14-copy_html"
    [ "$status" -eq 0 ]

    # Rerun -- -u flag means copy only if source is newer
    run_script "0x00-shell_basics/14-copy_html"
    [ "$status" -eq 0 ]

    echo "DIAG: cp -u is safe to rerun when source files exist" >&3
}

@test "14-copy_html: FAILS when no .html files exist (glob doesn't expand)" {
    run_script "0x00-shell_basics/14-copy_html"
    [ "$status" -ne 0 ]

    echo "DIAG: cp fails -- no .html files to copy" >&3
    echo "DIAG: stderr: $stderr" >&3
}

# ============================================================================
# 16-clean_emacs: rm *~
# KEY BUG: Glob expansion -- fails when no *~ files exist (without nullglob)
# ============================================================================

@test "16-clean_emacs: removes emacs backup files" {
    touch file1.txt~ file2.py~ file3.sh~
    touch normal_file.txt

    run_script "0x00-shell_basics/16-clean_emacs"
    [ "$status" -eq 0 ]
    assert_file_not_exists "file1.txt~"
    assert_file_not_exists "file2.py~"
    assert_file_not_exists "file3.sh~"
    assert_file_exists "normal_file.txt"
}

@test "16-clean_emacs: FAILS on rerun -- no *~ files left" {
    touch file1.txt~
    run_script "0x00-shell_basics/16-clean_emacs"
    [ "$status" -eq 0 ]

    # Second run -- no *~ files, glob doesn't expand
    run_script "0x00-shell_basics/16-clean_emacs"
    [ "$status" -ne 0 ]

    echo "DIAG: rm *~ fails on rerun -- no backup files to delete" >&3
    echo "DIAG: stderr: $stderr" >&3
}

@test "16-clean_emacs: handles hidden backup files" {
    touch .hidden_file~
    touch visible_file~

    run_script "0x00-shell_basics/16-clean_emacs"
    [ "$status" -eq 0 ]
    # *~ does NOT match dotfiles by default
    assert_file_exists ".hidden_file~"
    assert_file_not_exists "visible_file~"
}

# ============================================================================
# 17-tree: mkdir -p welcome/to/holberton
# GOOD: This script IS idempotent (uses mkdir -p)
# ============================================================================

@test "17-tree: creates nested directory structure" {
    run_script "0x00-shell_basics/17-tree"
    [ "$status" -eq 0 ]
    assert_dir_exists "welcome/to/holberton"
}

@test "17-tree: idempotent -- rerun succeeds (mkdir -p)" {
    run_script "0x00-shell_basics/17-tree"
    [ "$status" -eq 0 ]

    run_script "0x00-shell_basics/17-tree"
    [ "$status" -eq 0 ]
    assert_dir_exists "welcome/to/holberton"

    echo "DIAG: mkdir -p is idempotent -- correct pattern" >&3
}

@test "17-tree: succeeds even with pre-existing partial structure" {
    mkdir -p welcome/to

    run_script "0x00-shell_basics/17-tree"
    [ "$status" -eq 0 ]
    assert_dir_exists "welcome/to/holberton"
}

@test "17-tree: FAILS when 'welcome' is a regular file" {
    touch welcome

    run_script "0x00-shell_basics/17-tree"
    [ "$status" -ne 0 ]

    echo "DIAG: mkdir -p fails -- 'welcome' is a file, not a directory" >&3
    echo "DIAG: stderr: $stderr" >&3
}

# ============================================================================
# 0-current_working_directory: pwd
# OUTPUT TEST: Verify output, not side effects
# ============================================================================

@test "0-current_working_directory: outputs current directory" {
    run_script "0x00-shell_basics/0-current_working_directory"
    [ "$status" -eq 0 ]
    [ -n "$output" ]
    [ -d "$output" ]
}

# ============================================================================
# 18-commas: ls -ampv
# OUTPUT TEST: Verify specific flags produce expected format
# ============================================================================

@test "18-commas: output contains comma separator" {
    touch file_a file_b

    run_script "0x00-shell_basics/18-commas"
    [ "$status" -eq 0 ]
    echo "$output" | grep -q ","
}

@test "18-commas: exits successfully on rerun" {
    touch file_a file_b

    run_script "0x00-shell_basics/18-commas"
    [ "$status" -eq 0 ]

    run_script "0x00-shell_basics/18-commas"
    [ "$status" -eq 0 ]
}

# ============================================================================
# 10-back: cd -
# KEY BUG: Depends on $OLDPWD being set; output varies by environment
# ============================================================================

@test "10-back: outputs previous directory via cd -" {
    local start_dir
    start_dir="$(pwd)"
    cd /tmp
    cd "$start_dir"

    run_script "0x00-shell_basics/10-back"
    [ "$status" -eq 0 ]
    [ -n "$output" ]
}
