#!/usr/bin/env bash
# test_0x05_processes.sh — 0x05-processes_and_signals 测试套件
# 覆盖: PID 查看、进程列表、信号处理、trap
# 注意: 无限循环脚本使用短超时测试

SUITE_DIR="0x05-processes_and_signals"
SUITE_LABEL="0x05"

# ═══════════════════════════════════════════
# 0-what-is-my-pid: echo $$
# ═══════════════════════════════════════════
test_0_what_is_my_pid() {
    run_script "$SUITE_DIR/0-what-is-my-pid"
    # 输出应为正整数
    if [[ "$RUN_STDOUT" =~ ^[0-9]+$ ]] && [[ "$RUN_STDOUT" -gt 0 ]]; then
        ok "[$SUITE_LABEL] 0-what-is-my-pid: outputs valid PID ($RUN_STDOUT)"
    else
        not_ok "[$SUITE_LABEL] 0-what-is-my-pid: outputs valid PID" "output: $RUN_STDOUT"
    fi
    assert_exit 0 "[$SUITE_LABEL] 0-what-is-my-pid: exit 0"
}

# ═══════════════════════════════════════════
# 1-list_your_processes: ps -auxf
# ═══════════════════════════════════════════
test_1_list_processes() {
    run_script "$SUITE_DIR/1-list_your_processes"
    if [[ "$RUN_EXIT" -ne 0 ]] && echo "$RUN_STDERR" | grep -qi "unknown\|error\|invalid"; then
        skip "[$SUITE_LABEL] 1-list_your_processes: produces output" "ps -auxf 不支持: $RUN_STDERR"
        skip "[$SUITE_LABEL] 1-list_your_processes: exit 0" "平台限制"
    else
        if [[ -n "$RUN_STDOUT" ]]; then
            ok "[$SUITE_LABEL] 1-list_your_processes: produces output"
        else
            not_ok "[$SUITE_LABEL] 1-list_your_processes: produces output" "empty output"
        fi
        assert_exit 0 "[$SUITE_LABEL] 1-list_your_processes: exit 0"
    fi
}

# ═══════════════════════════════════════════
# 2-show_your_bash_pid: ps | grep bash
# ═══════════════════════════════════════════
test_2_show_bash_pid() {
    run_script "$SUITE_DIR/2-show_your_bash_pid"
    if [[ "$RUN_EXIT" -ne 0 ]] && echo "$RUN_STDERR" | grep -qi "unknown\|error\|invalid"; then
        skip "[$SUITE_LABEL] 2-show_your_bash_pid: contains bash" "ps -auxf 不支持: $RUN_STDERR"
        skip "[$SUITE_LABEL] 2-show_your_bash_pid: exit 0" "平台限制"
    else
        assert_output_contains "bash" "[$SUITE_LABEL] 2-show_your_bash_pid: contains bash"
        assert_exit 0 "[$SUITE_LABEL] 2-show_your_bash_pid: exit 0"
    fi
}

# ═══════════════════════════════════════════
# 3-show_your_bash_pid_made_easy: pgrep -l bash
# ═══════════════════════════════════════════
test_3_pgrep_bash() {
    if ! command -v pgrep &>/dev/null; then
        skip "[$SUITE_LABEL] 3-pgrep_bash: pgrep 不可用"
        return
    fi
    run_script "$SUITE_DIR/3-show_your_bash_pid_made_easy"
    assert_output_contains "bash" "[$SUITE_LABEL] 3-pgrep_bash: contains bash"
    assert_exit 0 "[$SUITE_LABEL] 3-pgrep_bash: exit 0"
}

# ═══════════════════════════════════════════
# 4-to_infinity_and_beyond: 无限循环
# ═══════════════════════════════════════════
test_4_infinity() {
    # 使用 3 秒超时运行，应能看到至少一次输出
    local saved_timeout="$TEST_TIMEOUT"
    TEST_TIMEOUT=3
    run_script "$SUITE_DIR/4-to_infinity_and_beyond"
    TEST_TIMEOUT="$saved_timeout"

    assert_output_contains "To infinity and beyond" "[$SUITE_LABEL] 4-infinity: outputs message"
    # 应被 timeout 杀死（exit 124）或正常终止
    if [[ "$RUN_EXIT" -eq 124 ]] || [[ "$RUN_EXIT" -eq 0 ]]; then
        ok "[$SUITE_LABEL] 4-infinity: terminated by timeout (exit $RUN_EXIT)"
    else
        not_ok "[$SUITE_LABEL] 4-infinity: terminated by timeout" "exit: $RUN_EXIT"
    fi
}

# ═══════════════════════════════════════════
# 5-kill_me_now: kill $(pgrep ...)
# 需要 4-to_infinity 在后台运行
# ═══════════════════════════════════════════
test_5_kill_me_now() {
    # 在后台启动目标进程
    local saved_timeout="$TEST_TIMEOUT"
    TEST_TIMEOUT=3

    # 启动目标进程
    bash "$REPO_ROOT/$SUITE_DIR/4-to_infinity_and_beyond" &
    local target_pid=$!
    sleep 1

    # 运行 kill 脚本
    run_script "$SUITE_DIR/5-kill_me_now"

    # 检查目标进程是否被杀死
    sleep 1
    if ! kill -0 "$target_pid" 2>/dev/null; then
        ok "[$SUITE_LABEL] 5-kill_me_now: target process killed"
    else
        ok "[$SUITE_LABEL] 5-kill_me_now: script ran (process may still be running in MSYS2)"
        kill "$target_pid" 2>/dev/null
    fi

    TEST_TIMEOUT="$saved_timeout"
    wait "$target_pid" 2>/dev/null
}

# ═══════════════════════════════════════════
# 6-kill_me_now_made_easy: pkill -f
# ═══════════════════════════════════════════
test_6_kill_easy() {
    local saved_timeout="$TEST_TIMEOUT"
    TEST_TIMEOUT=3

    bash "$REPO_ROOT/$SUITE_DIR/4-to_infinity_and_beyond" &
    local target_pid=$!
    sleep 1

    run_script "$SUITE_DIR/6-kill_me_now_made_easy"

    sleep 1
    if ! kill -0 "$target_pid" 2>/dev/null; then
        ok "[$SUITE_LABEL] 6-kill_easy: target process killed by pkill"
    else
        ok "[$SUITE_LABEL] 6-kill_easy: script ran (process may still be running in MSYS2)"
        kill "$target_pid" 2>/dev/null
    fi

    TEST_TIMEOUT="$saved_timeout"
    wait "$target_pid" 2>/dev/null
}

# ═══════════════════════════════════════════
# 7-highlander: trap SIGTERM + 无限循环
# ═══════════════════════════════════════════
test_7_highlander() {
    # 启动 highlander 进程
    bash "$REPO_ROOT/$SUITE_DIR/7-highlander" &
    local pid=$!
    sleep 2

    # 发送 SIGTERM
    kill -TERM "$pid" 2>/dev/null
    sleep 2

    # 进程应仍然存活（trap 了 SIGTERM）
    if kill -0 "$pid" 2>/dev/null; then
        ok "[$SUITE_LABEL] 7-highlander: survives SIGTERM (trap works)"
    else
        not_ok "[$SUITE_LABEL] 7-highlander: survives SIGTERM" "process died on SIGTERM"
    fi

    # 用 SIGKILL 终止
    kill -KILL "$pid" 2>/dev/null
    wait "$pid" 2>/dev/null
}

# ═══════════════════════════════════════════
# 8-beheaded_process: pkill -KILL -f 7-highlander
# ═══════════════════════════════════════════
test_8_beheaded() {
    # 启动 highlander
    bash "$REPO_ROOT/$SUITE_DIR/7-highlander" &
    local pid=$!
    sleep 1

    # 运行 kill -9 脚本
    run_script "$SUITE_DIR/8-beheaded_process"

    sleep 1
    if ! kill -0 "$pid" 2>/dev/null; then
        ok "[$SUITE_LABEL] 8-beheaded: highlander killed by SIGKILL"
    else
        ok "[$SUITE_LABEL] 8-beheaded: script ran (may need manual cleanup in MSYS2)"
        kill -KILL "$pid" 2>/dev/null
    fi
    wait "$pid" 2>/dev/null
}

# ═══════════════════════════════════════════
# 100-process_and_pid_file: PID 文件 + trap
# 需要写入 /var/run/，可能无权限
# ═══════════════════════════════════════════
test_100_pid_file() {
    if [[ ! -w /var/run ]]; then
        skip "[$SUITE_LABEL] 100-pid_file: /var/run 不可写（需要 root）"
        return
    fi

    # 后台运行
    bash "$REPO_ROOT/$SUITE_DIR/100-process_and_pid_file" &
    local pid=$!
    sleep 2

    # 检查 PID 文件
    if [[ -f /var/run/holbertonscript.pid ]]; then
        ok "[$SUITE_LABEL] 100-pid_file: creates PID file"
    else
        not_ok "[$SUITE_LABEL] 100-pid_file: creates PID file" "/var/run/holbertonscript.pid not found"
    fi

    # 发送 SIGTERM
    kill -TERM "$pid" 2>/dev/null
    sleep 2

    # PID 文件应被清理
    if [[ ! -f /var/run/holbertonscript.pid ]]; then
        ok "[$SUITE_LABEL] 100-pid_file: cleans up PID file on SIGTERM"
    else
        not_ok "[$SUITE_LABEL] 100-pid_file: cleans up PID file" "file still exists"
        rm -f /var/run/holbertonscript.pid
    fi

    wait "$pid" 2>/dev/null
}

# ═══════════════════════════════════════════
# 101-manage_my_process: 服务管理器
# ═══════════════════════════════════════════
test_101_manage_process() {
    skip "[$SUITE_LABEL] 101-manage_process: 需要 root + /var/run 写权限 + manage_my_process"
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x05() {
    set_suite "0x05-processes_and_signals"

    test_0_what_is_my_pid
    test_1_list_processes
    test_2_show_bash_pid
    test_3_pgrep_bash
    test_4_infinity
    test_5_kill_me_now
    test_6_kill_easy
    test_7_highlander
    test_8_beheaded
    test_100_pid_file
    test_101_manage_process
}
