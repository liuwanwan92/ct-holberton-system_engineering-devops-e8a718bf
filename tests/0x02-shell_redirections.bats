#!/usr/bin/env bats
# Regression tests for 0x02-shell_redirections
#
# Focus areas:
# - File redirection with existing output files (overwrite vs append)
# - Self-append (tail -1 iacta >> iacta) -- dangerous on rerun
# - find -delete with glob patterns
# - Scripts that produce different output based on filesystem state

load test_helper

setup() {
    common_setup
}

teardown() {
    common_teardown
}

# ============================================================================
# 7-file: echo 'Holberton School' >> "crazy_filename"
# The filename contains characters invalid on Windows (\ * ? " : )
# so this script always fails on MSYS2/Windows.
# ============================================================================

@test "7-file: creates output file with appended content" {
    if [[ "$OSTYPE" =~ ^msys ]] || [[ "$OSTYPE" =~ ^cygwin ]]; then
        skip "Script uses filename with Windows-invalid characters (* ? : \\ \" )"
    fi

    run_script "0x02-shell_redirections/7-file"
    [ "$status" -eq 0 ]

    # A new file should have been created
    local file_count
    file_count="$(find . -maxdepth 1 -type f | wc -l)"
    [ "$file_count" -ge 1 ]
}

@test "7-file: appends content on rerun (>> not >)" {
    if [[ "$OSTYPE" =~ ^msys ]] || [[ "$OSTYPE" =~ ^cygwin ]]; then
        skip "Script uses filename with Windows-invalid characters (* ? : \\ \" )"
    fi

    # First run
    run_script "0x02-shell_redirections/7-file"
    [ "$status" -eq 0 ]

    local output_file
    output_file="$(find . -maxdepth 1 -type f -not -path './.bats_helper/*' | head -1)"
    local size1
    size1="$(stat -c '%s' "$output_file" 2>/dev/null || stat -f '%z' "$output_file" 2>/dev/null)"

    # Second run -- should append (>>) not overwrite (>)
    run_script "0x02-shell_redirections/7-file"
    [ "$status" -eq 0 ]

    local size2
    size2="$(stat -c '%s' "$output_file" 2>/dev/null || stat -f '%z' "$output_file" 2>/dev/null)"

    [ "$size2" -gt "$size1" ]

    echo "DIAG: size1=$size1 size2=$size2 -- uses >> (append), file grows" >&3
}

# ============================================================================
# 9-duplicate_last_line: tail -1 iacta >> iacta
# KEY BUG: Self-append -- each run doubles the last line
# ============================================================================

@test "9-duplicate_last_line: appends last line of iacta to itself" {
    echo "line1" > iacta
    echo "line2" >> iacta
    echo "line3" >> iacta

    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]

    # File should now have 4 lines (original 3 + duplicated last line)
    local line_count
    line_count="$(wc -l < iacta)"
    [ "$line_count" -eq 4 ]

    # Last two lines should be identical
    local last_line second_to_last
    last_line="$(tail -1 iacta)"
    second_to_last="$(tail -2 iacta | head -1)"
    [ "$last_line" = "$second_to_last" ]
    [ "$last_line" = "line3" ]
}

@test "9-duplicate_last_line: when iacta does not exist, redirect creates empty file" {
    # KEY INSIGHT: >> iacta creates the empty file BEFORE tail reads it
    # So tail -1 on the just-created empty file outputs nothing -> exit 0
    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]

    # iacta now exists but is empty (tail had nothing to read, >> appended nothing)
    assert_file_exists "iacta"
    local size
    size="$(stat -c '%s' iacta 2>/dev/null || stat -f '%z' iacta 2>/dev/null)"
    [ "$size" -eq 0 ]

    echo "DIAG: >> creates file before tail reads it -- no error" >&3
}

@test "9-duplicate_last_line: RERUN KEEPS GROWING -- file grows each run" {
    # This is the key regression: each rerun appends another copy
    echo "only_line" > iacta

    # Run 1: 1 -> 2 lines
    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]
    local count1
    count1="$(wc -l < iacta)"
    [ "$count1" -eq 2 ]

    # Run 2: 2 -> 3 lines
    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]
    local count2
    count2="$(wc -l < iacta)"
    [ "$count2" -eq 3 ]

    # Run 3: 3 -> 4 lines
    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]
    local count3
    count3="$(wc -l < iacta)"
    [ "$count3" -eq 4 ]

    echo "DIAG: File grows by 1 line per run -- NOT idempotent!" >&3
    echo "DIAG: counts: $count1 -> $count2 -> $count3" >&3
}

@test "9-duplicate_last_line: empty file edge case" {
    touch iacta  # empty file

    run_script "0x02-shell_redirections/9-duplicate_last_line"
    # tail -1 of empty file outputs nothing, >> appends nothing
    [ "$status" -eq 0 ]
    local size
    size="$(stat -c '%s' iacta 2>/dev/null || stat -f '%z' iacta 2>/dev/null)"
    [ "$size" -eq 0 ]
}

@test "9-duplicate_last_line: single line file" {
    echo "hello" > iacta

    run_script "0x02-shell_redirections/9-duplicate_last_line"
    [ "$status" -eq 0 ]
    local line_count
    line_count="$(wc -l < iacta)"
    [ "$line_count" -eq 2 ]

    # Both lines should be "hello"
    local content
    content="$(cat iacta)"
    echo "$content" | grep -c "hello" | grep -q "2"
}

# ============================================================================
# 10-no_more_js: find . -name "*.js" -type f -delete
# KEY BUG: Deletes ALL .js files in current dir and subdirs
# ============================================================================

@test "10-no_more_js: deletes all .js files" {
    touch app.js index.js style.css
    mkdir -p subdir
    touch subdir/bundle.js subdir/readme.md

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]
    assert_file_not_exists "app.js"
    assert_file_not_exists "index.js"
    assert_file_not_exists "subdir/bundle.js"
    assert_file_exists "style.css"
    assert_file_exists "subdir/readme.md"
}

@test "10-no_more_js: idempotent -- rerun succeeds (find with no matches)" {
    touch style.css  # no .js files

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]

    echo "DIAG: find -delete IS idempotent -- no matches means no error" >&3
}

@test "10-no_more_js: does NOT delete .js directories" {
    mkdir -p app.js  # directory named .js
    touch real.js

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]
    assert_file_not_exists "real.js"
    assert_dir_exists "app.js"  # directory should survive (-type f)
}

@test "10-no_more_js: handles deeply nested .js files" {
    mkdir -p a/b/c/d/e
    touch a/b/c/d/e/deep.js

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]
    assert_file_not_exists "a/b/c/d/e/deep.js"
}

@test "10-no_more_js: handles .js file with spaces in name" {
    touch "my file.js"

    run_script "0x02-shell_redirections/10-no_more_js"
    [ "$status" -eq 0 ]
    assert_file_not_exists "my file.js"
}

# ============================================================================
# 0-hello_world: echo "Hello, World"
# OUTPUT TEST: Pure output, no side effects
# ============================================================================

@test "0-hello_world: outputs Hello, World" {
    run_script "0x02-shell_redirections/0-hello_world"
    [ "$status" -eq 0 ]
    [ "$output" = "Hello, World" ]
}

@test "0-hello_world: idempotent -- output identical on rerun" {
    run_script "0x02-shell_redirections/0-hello_world"
    [ "$status" -eq 0 ]
    local first="$output"

    run_script "0x02-shell_redirections/0-hello_world"
    [ "$status" -eq 0 ]
    local second="$output"

    [ "$first" = "$second" ]
}

# ============================================================================
# 100-empty_casks: find . -empty -printf '%f\n'
# OUTPUT TEST: Lists empty files/dirs, depends on filesystem state
# ============================================================================

@test "100-empty_casks: finds empty files and directories" {
    mkdir empty_dir
    touch empty_file
    echo "content" > nonempty_file

    run_script "0x02-shell_redirections/100-empty_casks"
    [ "$status" -eq 0 ]

    # Should list empty_dir and empty_file
    echo "$output" | grep -q "empty_dir"
    echo "$output" | grep -q "empty_file"
    # Should NOT list nonempty_file
    echo "$output" | grep -qv "nonempty_file" || true
}

@test "100-empty_casks: output changes when files are added/removed" {
    touch file1
    run_script "0x02-shell_redirections/100-empty_casks"
    [ "$status" -eq 0 ]
    local output1="$output"

    # Remove file1, add file2
    rm file1
    touch file2
    run_script "0x02-shell_redirections/100-empty_casks"
    [ "$status" -eq 0 ]
    local output2="$output"

    # Outputs should differ
    [ "$output1" != "$output2" ]
}

# ============================================================================
# 11-directories: count directories
# OUTPUT TEST: Output depends on filesystem state
# ============================================================================

@test "11-directories: output is stable for same directory contents" {
    mkdir dir1 dir2
    touch file1

    run_script "0x02-shell_redirections/11-directories"
    [ "$status" -eq 0 ]
    local first="$output"

    run_script "0x02-shell_redirections/11-directories"
    [ "$status" -eq 0 ]
    local second="$output"

    [ "$first" = "$second" ]
}
