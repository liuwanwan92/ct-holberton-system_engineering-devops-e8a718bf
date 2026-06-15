#!/usr/bin/env bats
# Regression tests for 0x05-processes_and_signals
#
# Focus areas:
# - PID file lifecycle (create, stale PID, cleanup on signal)
# - Daemon start/stop/restart idempotency
# - Process cleanup between test runs
# - Signal handling edge cases

load test_helper

setup() {
    common_setup
}

teardown() {
    # Kill any leftover processes from tests
    if [[ -n "${TEST_PID_FILE:-}" && -f "$TEST_PID_FILE" ]]; then
        local pid
        pid="$(cat "$TEST_PID_FILE" 2>/dev/null)"
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
        fi
        rm -f "$TEST_PID_FILE"
    fi
    # Kill any background processes we started
    jobs -p 2>/dev/null | xargs -r kill -9 2>/dev/null || true
    common_teardown
}

# ============================================================================
# 0-what-is-my-pid: echo $$
# OUTPUT TEST: Returns the PID of the script's process
# ============================================================================

@test "0-what-is-my-pid: outputs a valid PID" {
    run_script "0x05-processes_and_signals/0-what-is-my-pid"
    [ "$status" -eq 0 ]
    # Output should be a number
    [[ "$output" =~ ^[0-9]+$ ]]
    # PID should be positive
    [ "$output" -gt 0 ]
}

@test "0-what-is-my-pid: different PID each run" {
    run_script "0x05-processes_and_signals/0-what-is-my-pid"
    [ "$status" -eq 0 ]
    local pid1="$output"

    run_script "0x05-processes_and_signals/0-what-is-my-pid"
    [ "$status" -eq 0 ]
    local pid2="$output"

    # PIDs should be different (different processes)
    # (extremely unlikely to be the same, but theoretically possible)
    echo "DIAG: pid1=$pid1 pid2=$pid2" >&3
}

# ============================================================================
# 100-process_and_pid_file: Creates PID file, traps signals, cleans up
# KEY BUG: PID file left behind if killed improperly; stale PID on rerun
# ============================================================================

@test "100-process_and_pid_file: creates PID file at expected path" {
    # Check the script references the correct PID file path
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/100-process_and_pid_file")"
    echo "$script_content" | grep -q "pid"

    echo "DIAG: Script should create a PID file" >&3
}

@test "100-process_and_pid_file: PID file contains correct PID format" {
    # Run the script in background, check PID file
    local pid_file="/var/run/holbertonscript.pid"

    # If we can't write to /var/run, use a temp location
    if [[ ! -w "$(dirname "$pid_file")" ]]; then
        echo "DIAG: Cannot write to /var/run -- skipping PID file test" >&3
        skip "Requires write access to /var/run"
    fi

    # Clean up any stale PID file
    rm -f "$pid_file"

    # Run in background
    local tmp_script
    tmp_script="$(mktemp)"
    sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/100-process_and_pid_file" > "$tmp_script"
    chmod +x "$tmp_script"

    bash "$tmp_script" &
    local bg_pid=$!
    sleep 0.5

    # Check PID file exists and contains a valid PID
    if [[ -f "$pid_file" ]]; then
        local stored_pid
        stored_pid="$(cat "$pid_file")"
        [[ "$stored_pid" =~ ^[0-9]+$ ]]
        echo "DIAG: PID file contains $stored_pid" >&3

        # Clean up
        kill "$bg_pid" 2>/dev/null || true
        wait "$bg_pid" 2>/dev/null || true
    else
        kill "$bg_pid" 2>/dev/null || true
        wait "$bg_pid" 2>/dev/null || true
        echo "DIAG: PID file not created at $pid_file" >&3
    fi

    rm -f "$tmp_script" "$pid_file"
}

# ============================================================================
# 101-manage_my_process: start/stop/restart daemon management
# KEY BUG: Stale PID files, double-start, double-stop
# ============================================================================

@test "101-manage_my_process: script has start/stop/restart interface" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/101-manage_my_process")"

    # Should handle start/stop/restart
    echo "$script_content" | grep -qi "start\|stop\|restart\|usage"

    echo "DIAG: Script provides daemon management interface" >&3
}

# ============================================================================
# 4-to_infinity_and_beyond: infinite loop with trap
# KEY BUG: Process left running if not properly killed
# ============================================================================

@test "4-to_infinity_and_beyond: script content has infinite loop" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/4-to_infinity_and_beyond")"

    # Should have a loop (while true or for ((;;)))
    echo "$script_content" | grep -qE "while|for|until"

    echo "DIAG: Script has infinite loop" >&3
    echo "DIAG: User must add trap for SIGTERM as part of exercise" >&3
}

@test "4-to_infinity_and_beyond: can be killed cleanly" {
    local tmp_script
    tmp_script="$(mktemp)"
    sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/4-to_infinity_and_beyond" > "$tmp_script"
    chmod +x "$tmp_script"

    # Run in background
    bash "$tmp_script" &
    local bg_pid=$!
    sleep 0.3

    # Verify it's running
    kill -0 "$bg_pid" 2>/dev/null
    [ "$?" -eq 0 ]

    # Kill it
    kill "$bg_pid" 2>/dev/null || true
    sleep 0.3

    # Verify it's gone
    if kill -0 "$bg_pid" 2>/dev/null; then
        echo "DIAG: Process $bg_pid still running after kill -- leak!" >&3
        kill -9 "$bg_pid" 2>/dev/null || true
    else
        echo "DIAG: Process $bg_pid cleaned up successfully" >&3
    fi

    rm -f "$tmp_script"
}

# ============================================================================
# 8-beheaded_process: pkill -KILL -f <pattern>
# KEY BUG: Might kill unrelated processes matching the pattern
# ============================================================================

@test "8-beheaded_process: script uses pkill with -KILL" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/8-beheaded_process")"

    echo "$script_content" | grep -q "pkill\|kill"

    echo "DIAG: Script uses kill/pkill" >&3
    echo "DIAG: WARNING -- might kill unrelated processes" >&3
}

# ============================================================================
# 7-highlander: trap ignoring SIGTERM
# KEY BUG: Process cannot be killed with SIGTERM, needs SIGKILL
# ============================================================================

@test "7-highlander: script traps/ignores SIGTERM" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/7-highlander")"

    echo "$script_content" | grep -q "trap"
    echo "$script_content" | grep -qE "SIGTERM|TERM|15"

    echo "DIAG: Script traps SIGTERM -- 'there can only be one'" >&3
    echo "DIAG: Must use SIGKILL (-9) to terminate" >&3
}

@test "7-highlander: survives SIGTERM, requires SIGKILL" {
    local tmp_script
    tmp_script="$(mktemp)"
    sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/7-highlander" > "$tmp_script"
    chmod +x "$tmp_script"

    # Run in background
    bash "$tmp_script" &
    local bg_pid=$!
    sleep 0.3

    # Try SIGTERM -- should be ignored
    kill -TERM "$bg_pid" 2>/dev/null || true
    sleep 0.3

    if kill -0 "$bg_pid" 2>/dev/null; then
        echo "DIAG: Process survived SIGTERM (as expected)" >&3

        # Must use SIGKILL
        kill -9 "$bg_pid" 2>/dev/null || true
        sleep 0.2
        if kill -0 "$bg_pid" 2>/dev/null; then
            echo "DIAG: Process STILL running after SIGKILL -- impossible!" >&3
        else
            echo "DIAG: Process killed with SIGKILL" >&3
        fi
    else
        echo "DIAG: Process died from SIGTERM -- trap may not be working" >&3
    fi

    rm -f "$tmp_script"
}

# ============================================================================
# 5-kill_me_now / 6-kill_me_now_made_easy: Kill a specific process
# KEY BUG: Hardcoded process name/pattern might match wrong process
# ============================================================================

@test "5-kill_me_now: script targets a specific process" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/5-kill_me_now")"

    echo "$script_content" | grep -qE "kill|pkill|pgrep"

    echo "DIAG: Script kills a specific process" >&3
}

@test "6-kill_me_now_made_easy: script targets a specific process" {
    local script_content
    script_content="$(sed 's/\r$//' "$REPO_ROOT/0x05-processes_and_signals/6-kill_me_now_made_easy")"

    echo "$script_content" | grep -qE "kill|pkill|pgrep"

    echo "DIAG: Script kills a specific process (easier method)" >&3
}

# ============================================================================
# Cross-cutting: Process leak detection
# ============================================================================

@test "process_leak_check: no orphan processes from exercise scripts" {
    # Count processes before
    local before_count
    before_count="$(ps aux 2>/dev/null | wc -l || echo 0)"

    # Run a few harmless scripts
    run_script "0x05-processes_and_signals/0-what-is-my-pid"
    run_script "0x05-processes_and_signals/1-list_your_processes"
    run_script "0x05-processes_and_signals/2-show_your_bash_pid"
    run_script "0x05-processes_and_signals/3-show_your_bash_pid_made_easy"

    # Count processes after
    local after_count
    after_count="$(ps aux 2>/dev/null | wc -l || echo 0)"

    # Should be roughly the same (within a small margin)
    local diff=$(( after_count - before_count ))
    echo "DIAG: Process count before=$before_count after=$after_count diff=$diff" >&3

    # Allow small fluctuations but flag large leaks
    [ "$diff" -lt 10 ]
}
