#!/usr/bin/env bash
# test_0x04_loops.sh — 0x04-loops_conditions_and_parsing 测试套件
# 覆盖: for/while/until 循环、条件分支、FizzBuzz、文件解析

SUITE_DIR="0x04-loops_conditions_and_parsing"
SUITE_LABEL="0x04"

# ═══════════════════════════════════════════
# 1-for_holberton_school: 打印 10 次
# ═══════════════════════════════════════════
test_1_for() {
    run_script "$SUITE_DIR/1-for_holberton_school"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 10 ]]; then
        ok "[$SUITE_LABEL] 1-for_holberton_school: 10 lines"
    else
        not_ok "[$SUITE_LABEL] 1-for_holberton_school: 10 lines" "got $line_count"
    fi
    # 每行都应是 "Holberton School"
    local unique_lines
    unique_lines="$(echo "$RUN_STDOUT" | sort -u | wc -l)"
    if [[ "$unique_lines" -eq 1 ]] && [[ "$RUN_STDOUT" == *"Holberton School"* ]]; then
        ok "[$SUITE_LABEL] 1-for_holberton_school: all lines = Holberton School"
    else
        not_ok "[$SUITE_LABEL] 1-for_holberton_school: all lines = Holberton School" "output: $RUN_STDOUT"
    fi
    assert_exit 0 "[$SUITE_LABEL] 1-for_holberton_school: exit 0"
}

# ═══════════════════════════════════════════
# 2-while_holberton_school: 同样 10 次
# ═══════════════════════════════════════════
test_2_while() {
    run_script "$SUITE_DIR/2-while_holberton_school"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 10 ]]; then
        ok "[$SUITE_LABEL] 2-while_holberton_school: 10 lines"
    else
        not_ok "[$SUITE_LABEL] 2-while_holberton_school: 10 lines" "got $line_count"
    fi
    assert_exit 0 "[$SUITE_LABEL] 2-while_holberton_school: exit 0"
}

# ═══════════════════════════════════════════
# 3-until_holberton_school: 同样 10 次
# ═══════════════════════════════════════════
test_3_until() {
    run_script "$SUITE_DIR/3-until_holberton_school"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 10 ]]; then
        ok "[$SUITE_LABEL] 3-until_holberton_school: 10 lines"
    else
        not_ok "[$SUITE_LABEL] 3-until_holberton_school: 10 lines" "got $line_count"
    fi
    assert_exit 0 "[$SUITE_LABEL] 3-until_holberton_school: exit 0"
}

# ═══════════════════════════════════════════
# 4-if_9_say_hi: 10 次 + 第 9 次 Hi
# ═══════════════════════════════════════════
test_4_if_9_say_hi() {
    run_script "$SUITE_DIR/4-if_9_say_hi"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 11 ]]; then
        ok "[$SUITE_LABEL] 4-if_9_say_hi: 11 lines (10 Holberton + 1 Hi)"
    else
        not_ok "[$SUITE_LABEL] 4-if_9_say_hi: 11 lines" "got $line_count"
    fi
    assert_output_contains "Hi" "[$SUITE_LABEL] 4-if_9_say_hi: contains Hi"
    assert_exit 0 "[$SUITE_LABEL] 4-if_9_say_hi: exit 0"
}

# ═══════════════════════════════════════════
# 5-4_bad_luck_8_is_your_chance
# ═══════════════════════════════════════════
test_5_bad_luck() {
    run_script "$SUITE_DIR/5-4_bad_luck_8_is_your_chance"
    assert_output_contains "bad luck" "[$SUITE_LABEL] 5-4_bad_luck: contains bad luck"
    assert_output_contains "good luck" "[$SUITE_LABEL] 5-4_bad_luck: contains good luck"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 10 ]]; then
        ok "[$SUITE_LABEL] 5-4_bad_luck: 10 lines"
    else
        not_ok "[$SUITE_LABEL] 5-4_bad_luck: 10 lines" "got $line_count"
    fi
    assert_exit 0 "[$SUITE_LABEL] 5-4_bad_luck: exit 0"
}

# ═══════════════════════════════════════════
# 6-superstitious_numbers: 1-20 + bad luck
# ═══════════════════════════════════════════
test_6_superstitious() {
    run_script "$SUITE_DIR/6-superstitious_numbers"
    assert_output_contains "bad luck from China" "[$SUITE_LABEL] 6-superstitious: bad luck from China"
    assert_output_contains "bad luck from Japan" "[$SUITE_LABEL] 6-superstitious: bad luck from Japan"
    assert_output_contains "bad luck from Italy" "[$SUITE_LABEL] 6-superstitious: bad luck from Italy"
    # 数字 1-20 应出现
    assert_output_contains "1" "[$SUITE_LABEL] 6-superstitious: contains number 1"
    assert_output_contains "20" "[$SUITE_LABEL] 6-superstitious: contains number 20"
    assert_exit 0 "[$SUITE_LABEL] 6-superstitious: exit 0"
}

# ═══════════════════════════════════════════
# 7-clock: 小时 0-12, 分钟 1-59
# ═══════════════════════════════════════════
test_7_clock() {
    run_script "$SUITE_DIR/7-clock"
    assert_output_contains "Hour: 0" "[$SUITE_LABEL] 7-clock: contains Hour: 0"
    assert_output_contains "Hour: 12" "[$SUITE_LABEL] 7-clock: contains Hour: 12"

    # 总行数：13 小时 * (1 Hour 行 + 59 分钟行) = 13 * 60 = 780
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 780 ]]; then
        ok "[$SUITE_LABEL] 7-clock: 780 lines (13h × 60)"
    else
        not_ok "[$SUITE_LABEL] 7-clock: 780 lines" "got $line_count"
    fi
    assert_exit 0 "[$SUITE_LABEL] 7-clock: exit 0"
}

# ═══════════════════════════════════════════
# 8-for_ls: 列出文件名去掉 # 前缀
# ═══════════════════════════════════════════
test_8_for_ls() {
    sandbox_create "0x04_8"
    touch "0-hello" "1-world" "2-test"
    run_script "$SUITE_DIR/8-for_ls"
    assert_output_contains "hello" "[$SUITE_LABEL] 8-for_ls: strips prefix, shows hello"
    assert_output_contains "world" "[$SUITE_LABEL] 8-for_ls: strips prefix, shows world"
    assert_exit 0 "[$SUITE_LABEL] 8-for_ls: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 9-to_file_or_not_to_file: 检查 holbertonschool 文件
# ═══════════════════════════════════════════
test_9_to_file_or_not() {
    # 情况 1: 文件存在且非空
    sandbox_create "0x04_9a"
    echo "content" > holbertonschool
    run_script "$SUITE_DIR/9-to_file_or_not_to_file"
    assert_output_contains "file exists" "[$SUITE_LABEL] 9-to_file: exists (non-empty file)"
    assert_output_contains "file is not empty" "[$SUITE_LABEL] 9-to_file: not empty"
    assert_output_contains "regular file" "[$SUITE_LABEL] 9-to_file: regular file"
    assert_exit 0 "[$SUITE_LABEL] 9-to_file: exit 0 (non-empty)"
    sandbox_cleanup

    # 情况 2: 文件不存在
    sandbox_create "0x04_9b"
    run_script "$SUITE_DIR/9-to_file_or_not_to_file"
    assert_output_contains "file does not exist" "[$SUITE_LABEL] 9-to_file: does not exist"
    assert_exit 0 "[$SUITE_LABEL] 9-to_file: exit 0 (not exists)"
    sandbox_cleanup

    # 情况 3: 文件存在但为空
    sandbox_create "0x04_9c"
    touch holbertonschool
    run_script "$SUITE_DIR/9-to_file_or_not_to_file"
    assert_output_contains "file exists" "[$SUITE_LABEL] 9-to_file: exists (empty file)"
    assert_output_contains "file is empty" "[$SUITE_LABEL] 9-to_file: empty"
    assert_exit 0 "[$SUITE_LABEL] 9-to_file: exit 0 (empty)"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 10-fizzbuzz: 经典 FizzBuzz 1-100
# ═══════════════════════════════════════════
test_10_fizzbuzz() {
    run_script "$SUITE_DIR/10-fizzbuzz"
    local line_count
    line_count="$(echo "$RUN_STDOUT" | wc -l)"
    if [[ "$line_count" -eq 100 ]]; then
        ok "[$SUITE_LABEL] 10-fizzbuzz: 100 lines"
    else
        not_ok "[$SUITE_LABEL] 10-fizzbuzz: 100 lines" "got $line_count"
    fi

    # 验证关键行
    local lines
    lines="$(echo "$RUN_STDOUT")"
    local line1 line3 line5 line15 line100
    line1="$(echo "$lines" | sed -n '1p')"
    line3="$(echo "$lines" | sed -n '3p')"
    line5="$(echo "$lines" | sed -n '5p')"
    line15="$(echo "$lines" | sed -n '15p')"
    line100="$(echo "$lines" | sed -n '100p')"

    if [[ "$line1" == "1" ]]; then ok "[$SUITE_LABEL] 10-fizzbuzz: line 1 = 1"; else not_ok "[$SUITE_LABEL] 10-fizzbuzz: line 1" "got: $line1"; fi
    if [[ "$line3" == "Fizz" ]]; then ok "[$SUITE_LABEL] 10-fizzbuzz: line 3 = Fizz"; else not_ok "[$SUITE_LABEL] 10-fizzbuzz: line 3" "got: $line3"; fi
    if [[ "$line5" == "Buzz" ]]; then ok "[$SUITE_LABEL] 10-fizzbuzz: line 5 = Buzz"; else not_ok "[$SUITE_LABEL] 10-fizzbuzz: line 5" "got: $line5"; fi
    if [[ "$line15" == "FizzBuzz" ]]; then ok "[$SUITE_LABEL] 10-fizzbuzz: line 15 = FizzBuzz"; else not_ok "[$SUITE_LABEL] 10-fizzbuzz: line 15" "got: $line15"; fi
    if [[ "$line100" == "Buzz" ]]; then ok "[$SUITE_LABEL] 10-fizzbuzz: line 100 = Buzz"; else not_ok "[$SUITE_LABEL] 10-fizzbuzz: line 100" "got: $line100"; fi
    assert_exit 0 "[$SUITE_LABEL] 10-fizzbuzz: exit 0"
}

# ═══════════════════════════════════════════
# 100-read_and_cut: 解析 /etc/passwd
# ═══════════════════════════════════════════
test_100_read_and_cut() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 100-read_and_cut: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/100-read_and_cut"
    assert_output_contains "root" "[$SUITE_LABEL] 100-read_and_cut: contains root"
    assert_exit 0 "[$SUITE_LABEL] 100-read_and_cut: exit 0"
}

# ═══════════════════════════════════════════
# 101-tell_the_story_of_passwd: 解析 /etc/passwd
# ═══════════════════════════════════════════
test_101_tell_the_story() {
    if [[ ! -f /etc/passwd ]]; then
        skip "[$SUITE_LABEL] 101-tell_the_story: /etc/passwd 不存在"
        return
    fi
    run_script "$SUITE_DIR/101-tell_the_story_of_passwd"
    assert_output_contains "The user" "[$SUITE_LABEL] 101-tell_the_story: starts with 'The user'"
    assert_output_contains "gang" "[$SUITE_LABEL] 101-tell_the_story: contains gang"
    assert_exit 0 "[$SUITE_LABEL] 101-tell_the_story: exit 0"
}

# ═══════════════════════════════════════════
# 102-lets_parse_apache_logs: 解析 apache 日志
# ═══════════════════════════════════════════
test_102_parse_apache() {
    sandbox_create "0x04_102"
    # 使用标准 Apache 日志格式，确保 awk $1=IP $9=status
    cat > apache-access.log << 'APACHE_EOF'
192.168.1.1 - - [01/Jan/2020:00:00:01 +0000] "GET /index.html HTTP/1.1" 200 1234
10.0.0.2 - - [01/Jan/2020:00:00:02 +0000] "GET /about.html HTTP/1.1" 404 567
192.168.1.1 - - [01/Jan/2020:00:00:03 +0000] "POST /api HTTP/1.1" 200 890
APACHE_EOF
    run_script "$SUITE_DIR/102-lets_parse_apache_logs"
    assert_output_contains "192.168.1.1" "[$SUITE_LABEL] 102-parse_apache: contains IP"
    assert_output_contains "200" "[$SUITE_LABEL] 102-parse_apache: contains status 200"
    assert_exit 0 "[$SUITE_LABEL] 102-parse_apache: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 103-dig_the-data: 统计 apache 日志
# ═══════════════════════════════════════════
test_103_dig_the_data() {
    sandbox_create "0x04_103"
    cat > apache-access.log << 'APACHE_EOF'
192.168.1.1 - - [01/Jan/2020:00:00:01 +0000] "GET /index.html HTTP/1.1" 200 1234
10.0.0.2 - - [01/Jan/2020:00:00:02 +0000] "GET /about.html HTTP/1.1" 404 567
192.168.1.1 - - [01/Jan/2020:00:00:03 +0000] "POST /api HTTP/1.1" 200 890
192.168.1.1 - - [01/Jan/2020:00:00:04 +0000] "GET /home HTTP/1.1" 301 0
APACHE_EOF
    run_script "$SUITE_DIR/103-dig_the-data"
    assert_output_contains "192.168.1.1" "[$SUITE_LABEL] 103-dig_the_data: contains IP"
    # 输出应有计数前缀（uniq -c 格式）
    assert_output_matches "[0-9]+" "[$SUITE_LABEL] 103-dig_the_data: has count"
    assert_exit 0 "[$SUITE_LABEL] 103-dig_the_data: exit 0"
    sandbox_cleanup
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x04() {
    set_suite "0x04-loops_conditions_and_parsing"

    test_1_for
    test_2_while
    test_3_until
    test_4_if_9_say_hi
    test_5_bad_luck
    test_6_superstitious
    test_7_clock
    test_8_for_ls
    test_9_to_file_or_not
    test_10_fizzbuzz
    test_100_read_and_cut
    test_101_tell_the_story
    test_102_parse_apache
    test_103_dig_the_data
}
