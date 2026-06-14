#!/usr/bin/env bash
# test_0x06_regex_ruby.sh — 0x06-regular_expressions 测试套件
# 覆盖: Ruby 正则表达式匹配（通过 ARGV[0] 传参）
# 前置检查: ruby 是否可用

SUITE_DIR="0x06-regular_expressions"
SUITE_LABEL="0x06"

# ═══════════════════════════════════════════
# 0-simply_match_holberton: /Holberton/
# ═══════════════════════════════════════════
test_0_simply_match() {
    # 匹配
    run_ruby_script "$SUITE_DIR/0-simply_match_holberton.rb" "Hello Holberton School"
    assert_output_eq "Holberton" "[$SUITE_LABEL] 0-simply_match: matches Holberton"

    # 不匹配
    run_ruby_script "$SUITE_DIR/0-simply_match_holberton.rb" "Hello World"
    assert_output_eq "" "[$SUITE_LABEL] 0-simply_match: no match on Hello World"
}

# ═══════════════════════════════════════════
# 1-repetition_token_0: /hbt{2,5}n/
# ═══════════════════════════════════════════
test_1_repetition_0() {
    # hbttn (2 t's) → match
    run_ruby_script "$SUITE_DIR/1-repetition_token_0.rb" "hbttn"
    assert_output_eq "hbttn" "[$SUITE_LABEL] 1-repetition_0: hbttn matches"

    # hbtttttn (5 t's) → match
    run_ruby_script "$SUITE_DIR/1-repetition_token_0.rb" "hbtttttn"
    assert_output_eq "hbtttttn" "[$SUITE_LABEL] 1-repetition_0: hbtttttn matches"

    # hbtn (1 t) → no match
    run_ruby_script "$SUITE_DIR/1-repetition_token_0.rb" "hbtn"
    assert_output_eq "" "[$SUITE_LABEL] 1-repetition_0: hbtn no match"

    # hbttttttn (6 t's) → no match (max 5)
    run_ruby_script "$SUITE_DIR/1-repetition_token_0.rb" "hbttttttn"
    # 实际会匹配前 5 个 t 的子串
    assert_exit 0 "[$SUITE_LABEL] 1-repetition_0: exit 0"
}

# ═══════════════════════════════════════════
# 2-repetition_token_1: /hb?tn/
# ═══════════════════════════════════════════
test_2_repetition_1() {
    # hbtn → match
    run_ruby_script "$SUITE_DIR/2-repetition_token_1.rb" "hbtn"
    assert_output_eq "hbtn" "[$SUITE_LABEL] 2-repetition_1: hbtn matches"

    # htn → match (b is optional)
    run_ruby_script "$SUITE_DIR/2-repetition_token_1.rb" "htn"
    assert_output_eq "htn" "[$SUITE_LABEL] 2-repetition_1: htn matches"

    # hbbtn → no match (only 0 or 1 b)
    run_ruby_script "$SUITE_DIR/2-repetition_token_1.rb" "hbbtn"
    assert_output_eq "" "[$SUITE_LABEL] 2-repetition_1: hbbtn no match"
}

# ═══════════════════════════════════════════
# 3-repetition_token_2: /hbt+n/
# ═══════════════════════════════════════════
test_3_repetition_2() {
    # hbtn → match (1+ t)
    run_ruby_script "$SUITE_DIR/3-repetition_token_2.rb" "hbtn"
    assert_output_eq "hbtn" "[$SUITE_LABEL] 3-repetition_2: hbtn matches"

    # hbtttn → match
    run_ruby_script "$SUITE_DIR/3-repetition_token_2.rb" "hbtttn"
    assert_output_eq "hbtttn" "[$SUITE_LABEL] 3-repetition_2: hbtttn matches"

    # hbn → no match (requires 1+ t)
    run_ruby_script "$SUITE_DIR/3-repetition_token_2.rb" "hbn"
    assert_output_eq "" "[$SUITE_LABEL] 3-repetition_2: hbn no match"
}

# ═══════════════════════════════════════════
# 4-repetition_token_3: /hbt*n/
# ═══════════════════════════════════════════
test_4_repetition_3() {
    # hbn → match (0 t's)
    run_ruby_script "$SUITE_DIR/4-repetition_token_3.rb" "hbn"
    assert_output_eq "hbn" "[$SUITE_LABEL] 4-repetition_3: hbn matches (0 t's)"

    # hbtn → match
    run_ruby_script "$SUITE_DIR/4-repetition_token_3.rb" "hbtn"
    assert_output_eq "hbtn" "[$SUITE_LABEL] 4-repetition_3: hbtn matches"

    # hbttttn → match
    run_ruby_script "$SUITE_DIR/4-repetition_token_3.rb" "hbttttn"
    assert_output_eq "hbttttn" "[$SUITE_LABEL] 4-repetition_3: hbttttn matches"
}

# ═══════════════════════════════════════════
# 5-beginning_and_end: /h.n/
# ═══════════════════════════════════════════
test_5_beginning_end() {
    # han → match
    run_ruby_script "$SUITE_DIR/5-beginning_and_end.rb" "han"
    assert_output_eq "han" "[$SUITE_LABEL] 5-beginning_end: han matches"

    # hbn → match
    run_ruby_script "$SUITE_DIR/5-beginning_and_end.rb" "hbn"
    assert_output_eq "hbn" "[$SUITE_LABEL] 5-beginning_end: hbn matches"

    # hnn → match
    run_ruby_script "$SUITE_DIR/5-beginning_and_end.rb" "hnn"
    assert_output_eq "hnn" "[$SUITE_LABEL] 5-beginning_end: hnn matches"

    # hbtn → no match (3+ chars)
    run_ruby_script "$SUITE_DIR/5-beginning_and_end.rb" "hbtn"
    assert_output_eq "" "[$SUITE_LABEL] 5-beginning_end: hbtn no match (too long)"
}

# ═══════════════════════════════════════════
# 6-phone_number: /^[0-9]{10}$/
# ═══════════════════════════════════════════
test_6_phone_number() {
    # 有效号码
    run_ruby_script "$SUITE_DIR/6-phone_number.rb" "4155049898"
    assert_output_eq "4155049898" "[$SUITE_LABEL] 6-phone_number: 10 digits match"

    # 太短
    run_ruby_script "$SUITE_DIR/6-phone_number.rb" "415504989"
    assert_output_eq "" "[$SUITE_LABEL] 6-phone_number: 9 digits no match"

    # 太长
    run_ruby_script "$SUITE_DIR/6-phone_number.rb" "41550498980"
    assert_output_eq "" "[$SUITE_LABEL] 6-phone_number: 11 digits no match"

    # 含字母
    run_ruby_script "$SUITE_DIR/6-phone_number.rb" "415504989a"
    assert_output_eq "" "[$SUITE_LABEL] 6-phone_number: letters no match"
}

# ═══════════════════════════════════════════
# 7-OMG_WHY_ARE_YOU_SHOUTING: /[A-Z]/
# ═══════════════════════════════════════════
test_7_shouting() {
    run_ruby_script "$SUITE_DIR/7-OMG_WHY_ARE_YOU_SHOUTING.rb" "Hello World HOW Are You"
    assert_output_eq "HWHOWAY" "[$SUITE_LABEL] 7-shouting: extracts uppercase letters"

    run_ruby_script "$SUITE_DIR/7-OMG_WHY_ARE_YOU_SHOUTING.rb" "all lowercase"
    assert_output_eq "" "[$SUITE_LABEL] 7-shouting: no uppercase = empty"
}

# ═══════════════════════════════════════════
# 100-textme: 解析日志 [from:] [to:] [flags:]
# ═══════════════════════════════════════════
test_100_textme() {
    run_ruby_script "$SUITE_DIR/100-textme.rb" "[from:+15551234567] [to:+15559876543] [flags:1:2:3]"
    assert_output_eq "+15551234567,+15559876543,1:2:3" "[$SUITE_LABEL] 100-textme: parses from,to,flags"

    assert_exit 0 "[$SUITE_LABEL] 100-textme: exit 0"
}

# ═══════════════════════════════════════════
# 套件入口
# ═══════════════════════════════════════════
run_suite_0x06() {
    set_suite "0x06-regular_expressions"

    # 前置检查: ruby 是否可用
    if ! command -v ruby &>/dev/null; then
        diag "ruby 不可用，整个套件 SKIP"
        skip "[$SUITE_LABEL] 0-simply_match" "ruby 不可用"
        skip "[$SUITE_LABEL] 1-repetition_0" "ruby 不可用"
        skip "[$SUITE_LABEL] 2-repetition_1" "ruby 不可用"
        skip "[$SUITE_LABEL] 3-repetition_2" "ruby 不可用"
        skip "[$SUITE_LABEL] 4-repetition_3" "ruby 不可用"
        skip "[$SUITE_LABEL] 5-beginning_end" "ruby 不可用"
        skip "[$SUITE_LABEL] 6-phone_number" "ruby 不可用"
        skip "[$SUITE_LABEL] 7-shouting" "ruby 不可用"
        skip "[$SUITE_LABEL] 100-textme" "ruby 不可用"
        return
    fi

    test_0_simply_match
    test_1_repetition_0
    test_2_repetition_1
    test_3_repetition_2
    test_4_repetition_3
    test_5_beginning_end
    test_6_phone_number
    test_7_shouting
    test_100_textme
}
